#!/bin/bash
# À placer dans sprint/patient/deploy.sh
# Prérequis : le framework doit déjà être compilé (sprint/deploy.sh => sprint/jar/framework.jar)

SRC="src/main/java"
BUILD="build/classes"
LIB="../lib/servlet-api.jar"
JSON="../lib/json-20240303.jar"
FRAMEWORK_JAR="../jar/framework.jar"

VIEWS="src/main/webapp/WEB-INF/views"
RESOURCES="src/main/resources"

TEST_WEBAPP="test/webapp"
TEST_BUILD="test/webapp/WEB-INF/classes"   
WAR_OUT="test/build/patient.war"

TOMCAT_WEBAPPS="${TOMCAT_WEBAPPS:-/home/rovatians/Téléchargements/logiciel/tomcat/apache-tomcat-10.0.16/webapps}"

if [ ! -f "$FRAMEWORK_JAR" ]; then
    echo "framework.jar introuvable ($FRAMEWORK_JAR) : lance d'abord ../deploy.sh"
    exit 1
fi

mkdir -p $BUILD $TEST_WEBAPP/WEB-INF/lib $TEST_BUILD $TEST_WEBAPP/WEB-INF/views test/build

echo "==== [1/4] LIBRAIRIES ===="
cp $FRAMEWORK_JAR $TEST_WEBAPP/WEB-INF/lib/framework.jar
[ -f "$TEST_WEBAPP/WEB-INF/lib/$(basename $JSON)" ] || cp $JSON $TEST_WEBAPP/WEB-INF/lib/
if ! ls $TEST_WEBAPP/WEB-INF/lib/postgresql*.jar >/dev/null 2>&1; then
    echo "Driver PostgreSQL absent de $TEST_WEBAPP/WEB-INF/lib, télécharge-le :"
    echo "  curl -L -o $TEST_WEBAPP/WEB-INF/lib/postgresql-42.7.4.jar https://repo1.maven.org/maven2/org/postgresql/postgresql/42.7.4/postgresql-42.7.4.jar"
    exit 1
fi
echo "framework.jar copié"

echo "==== [2/4] COMPILATION PATIENT (controllers, models, repository) ===="
CP="$LIB:$(find "$TEST_WEBAPP/WEB-INF/lib" -name '*.jar' | tr '\n' ':')"
rm -rf $BUILD/* $TEST_BUILD/*
javac -cp "$CP" -parameters -d $BUILD $(find $SRC -name "*.java")
if [ $? -ne 0 ]; then echo "Erreur compilation patient"; exit 1; fi
cp -r $BUILD/. "$TEST_BUILD/"JSON
[ -d "$RESOURCES" ] && cp -r $RESOURCES/. "$TEST_BUILD/"
rm -rf $TEST_WEBAPP/WEB-INF/views/*
[ -d "$VIEWS" ] && cp -r $VIEWS/. $TEST_WEBAPP/WEB-INF/views/
[ -f "$TEST_WEBAPP/WEB-INF/web.xml" ] || echo "Attention : $TEST_WEBAPP/WEB-INF/web.xml est absent"

echo "==== [3/4] CREATION WAR ===="
jar cf $WAR_OUT -C $TEST_WEBAPP .
echo "patient.war créé"

echo "==== [4/4] DEPLOIEMENT TOMCAT ===="
if [ -d "$TOMCAT_WEBAPPS" ]; then
    rm -rf "$TOMCAT_WEBAPPS/patient" "$TOMCAT_WEBAPPS/patient.war"
    cp $WAR_OUT "$TOMCAT_WEBAPPS/"
    echo "Déployé dans $TOMCAT_WEBAPPS"
else
    echo "Tomcat introuvable à : $TOMCAT_WEBAPPS"
fi

echo "→ http://localhost:8081/patient/"