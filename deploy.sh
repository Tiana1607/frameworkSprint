#!/usr/bin/env bash

set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# ---------- Configuration ----------
CATALINA_HOME="${CATALINA_HOME:-$HOME/apache-tomcat-10.0.16}"
APP_NAME="${APP_NAME:-monapp}"            # contexte : http://localhost:PORT/monapp
TOMCAT_PORT="${TOMCAT_PORT:-8081}"
FRONT_SERVLET="${FRONT_SERVLET:-mg.itu.FrontControllerServlet}"   # à adapter si le package diffère
PG_JDBC_VERSION="${PG_JDBC_VERSION:-42.7.4}"

# Framework
FRAMEWORK_SRC="$ROOT/src/main/java"
FRAMEWORK_BUILD="$ROOT/build/framework"
FRAMEWORK_JAR="$ROOT/build/mg-itu-framework.jar"

# Web service patient
PATIENT_DIR="$ROOT/patient"
PATIENT_SRC="$PATIENT_DIR/src/main/java"
PATIENT_RES="$PATIENT_DIR/src/main/resources"
PATIENT_VIEWS="$PATIENT_DIR/src/main/webapp/WEB-INF/views"
PATIENT_BUILD="$PATIENT_DIR/build/classes"
STAGE="$PATIENT_DIR/test/webapp"                      # dossier assemblé puis zippé en war
WAR_FILE="$PATIENT_DIR/build/$APP_NAME.war"
EXTRA_LIBS="$ROOT/lib"                                # jars optionnels du framework (facultatif)

# ---------- Utilitaires ----------
log()  { printf '\n\033[1;34m==> %s\033[0m\n' "$*"; }
ok()   { printf '\033[1;32m    OK\033[0m %s\n' "$*"; }
die()  { printf '\033[1;31mERREUR :\033[0m %s\n' "$*" >&2; exit 1; }

TARGET="all"
RESTART=1
for arg in "$@"; do
  case "$arg" in
    all|framework|patient) TARGET="$arg" ;;
    --no-restart)          RESTART=0 ;;
    -h|--help)             sed -n '2,15p' "$0"; exit 0 ;;
    *) die "argument inconnu : $arg (voir --help)" ;;
  esac
done

check_prereqs() {
  command -v javac >/dev/null || die "javac introuvable (installe openjdk-17-jdk)"
  command -v jar   >/dev/null || die "jar introuvable (installe openjdk-17-jdk)"
  [[ -d "$CATALINA_HOME" ]] || die "Tomcat introuvable : $CATALINA_HOME (exporte CATALINA_HOME)"
  [[ -f "$CATALINA_HOME/lib/servlet-api.jar" ]] || die "servlet-api.jar absent de $CATALINA_HOME/lib"
}

# classpath de compilation : servlet-api + jars optionnels
base_classpath() {
  local cp="$CATALINA_HOME/lib/servlet-api.jar"
  if [[ -d "$EXTRA_LIBS" ]]; then
    for j in "$EXTRA_LIBS"/*.jar; do [[ -e "$j" ]] && cp="$cp:$j"; done
  fi
  echo "$cp"
}

# ---------- 1. Framework -> jar ----------
build_framework() {
  log "Framework : compilation de $FRAMEWORK_SRC"
  [[ -d "$FRAMEWORK_SRC" ]] || die "sources du framework introuvables : $FRAMEWORK_SRC"
  rm -rf "$FRAMEWORK_BUILD"; mkdir -p "$FRAMEWORK_BUILD" "$(dirname "$FRAMEWORK_JAR")"
  find "$FRAMEWORK_SRC" -name '*.java' > "$ROOT/build/framework-sources.txt"
  javac -encoding UTF-8 -parameters -cp "$(base_classpath)" \
        -d "$FRAMEWORK_BUILD" @"$ROOT/build/framework-sources.txt"
  jar cf "$FRAMEWORK_JAR" -C "$FRAMEWORK_BUILD" .
  ok "jar : $FRAMEWORK_JAR"
}

# ---------- 2. Patient -> classes ----------
build_patient() {
  log "Patient : compilation de $PATIENT_SRC"
  [[ -f "$FRAMEWORK_JAR" ]] || die "jar du framework absent : lance d'abord ./deploy.sh framework"
  [[ -d "$PATIENT_SRC"   ]] || die "sources introuvables : $PATIENT_SRC"

  mkdir -p "$STAGE/WEB-INF/lib" "$STAGE/WEB-INF/classes" "$PATIENT_DIR/build"

  # Driver JDBC PostgreSQL (téléchargé une seule fois)
  local pg_jar="$STAGE/WEB-INF/lib/postgresql-$PG_JDBC_VERSION.jar"
  if [[ ! -f "$pg_jar" ]]; then
    log "Téléchargement du driver JDBC PostgreSQL $PG_JDBC_VERSION"
    curl -fsSL -o "$pg_jar" \
      "https://repo1.maven.org/maven2/org/postgresql/postgresql/$PG_JDBC_VERSION/postgresql-$PG_JDBC_VERSION.jar" \
      || die "téléchargement impossible : dépose le jar à la main dans $STAGE/WEB-INF/lib"
  fi

  rm -rf "$PATIENT_BUILD"; mkdir -p "$PATIENT_BUILD"
  find "$PATIENT_SRC" -name '*.java' > "$PATIENT_DIR/build/patient-sources.txt"
  javac -encoding UTF-8 -parameters \
        -cp "$(base_classpath):$FRAMEWORK_JAR:$pg_jar" \
        -d "$PATIENT_BUILD" @"$PATIENT_DIR/build/patient-sources.txt"
  ok "classes : $PATIENT_BUILD"
}

# ---------- 3. Assemblage + war ----------
package_war() {
  log "Assemblage de $STAGE"
  # classes
  rm -rf "$STAGE/WEB-INF/classes"; mkdir -p "$STAGE/WEB-INF/classes"
  cp -r "$PATIENT_BUILD"/. "$STAGE/WEB-INF/classes/"
  [[ -d "$PATIENT_RES" ]] && cp -r "$PATIENT_RES"/. "$STAGE/WEB-INF/classes/"
  # jar du framework (remplace l'ancien)
  rm -f "$STAGE/WEB-INF/lib/mg-itu-framework.jar"
  cp "$FRAMEWORK_JAR" "$STAGE/WEB-INF/lib/"
  # vues
  if [[ -d "$PATIENT_VIEWS" ]]; then
    rm -rf "$STAGE/WEB-INF/views"; mkdir -p "$STAGE/WEB-INF/views"
    cp -r "$PATIENT_VIEWS"/. "$STAGE/WEB-INF/views/"
  fi
  # web.xml : généré seulement s'il n'existe pas
  if [[ ! -f "$STAGE/WEB-INF/web.xml" ]]; then
    cat > "$STAGE/WEB-INF/web.xml" << XML
<?xml version="1.0" encoding="UTF-8"?>
<web-app xmlns="https://jakarta.ee/xml/ns/jakartaee" version="5.0">
  <servlet>
    <servlet-name>FrontController</servlet-name>
    <servlet-class>$FRONT_SERVLET</servlet-class>
    <load-on-startup>1</load-on-startup>
  </servlet>
  <servlet-mapping>
    <servlet-name>FrontController</servlet-name>
    <url-pattern>/app/*</url-pattern>
  </servlet-mapping>
</web-app>
XML
    ok "web.xml généré (adapte-le si tu as un listener ou d'autres paramètres)"
  fi

  log "Création du war"
  rm -f "$WAR_FILE"
  (cd "$STAGE" && jar cf "$WAR_FILE" .)
  ok "war : $WAR_FILE"
}

# ---------- 4. Déploiement Tomcat ----------
deploy_tomcat() {
  log "Déploiement sur Tomcat ($CATALINA_HOME)"
  if (( RESTART )); then
    "$CATALINA_HOME/bin/shutdown.sh" >/dev/null 2>&1 || true
    for _ in {1..15}; do pgrep -f "catalina.*$CATALINA_HOME" >/dev/null || break; sleep 1; done
  fi
  rm -rf "$CATALINA_HOME/webapps/$APP_NAME" "$CATALINA_HOME/webapps/$APP_NAME.war"
  cp "$WAR_FILE" "$CATALINA_HOME/webapps/$APP_NAME.war"
  ok "copié dans webapps/$APP_NAME.war"

  if (( RESTART )); then
    "$CATALINA_HOME/bin/startup.sh" >/dev/null
    log "Attente de http://localhost:$TOMCAT_PORT/$APP_NAME/"
    local code="000"
    for _ in {1..40}; do
      code="$(curl -s -o /dev/null -w '%{http_code}' "http://localhost:$TOMCAT_PORT/$APP_NAME/" || true)"
      [[ "$code" != "000" ]] && break
      sleep 1
    done
    [[ "$code" == "000" ]] && die "Tomcat ne répond pas (voir $CATALINA_HOME/logs/catalina.out)"
    ok "Tomcat répond (HTTP $code) : http://localhost:$TOMCAT_PORT/$APP_NAME/app/"
  fi
}

# ---------- Orchestration ----------
check_prereqs
mkdir -p "$ROOT/build"
case "$TARGET" in
  framework) build_framework ;;
  patient)   build_patient; package_war; deploy_tomcat ;;
  all)       build_framework; build_patient; package_war; deploy_tomcat ;;
esac
log "Terminé"