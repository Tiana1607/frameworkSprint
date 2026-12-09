package main.java.models;

import java.time.LocalDate;
import java.time.LocalDateTime;

public class Patient {
    private long id;
    private Long utilisateurId;
    private String nom;
    private String prenom;
    private LocalDate dateNaissance;
    private char sexe;
    private String groupeSanguin;
    private String telephone;
    private String adresse;
    private Long medecinReferentId;
    private LocalDateTime creeLe;

    public Patient() {
    }

    public Patient(long id, Long utilisateurId, String nom, String prenom,
            LocalDate dateNaissance, char sexe, String groupeSanguin,
            String telephone, String adresse, Long medecinReferentId,
            LocalDateTime creeLe) {
        this.id = id;
        this.utilisateurId = utilisateurId;
        this.nom = nom;
        this.prenom = prenom;
        this.dateNaissance = dateNaissance;
        this.sexe = sexe;
        this.groupeSanguin = groupeSanguin;
        this.telephone = telephone;
        this.adresse = adresse;
        this.medecinReferentId = medecinReferentId;
        this.creeLe = creeLe;
    }

    public long getId() {
        return id;
    }

    public void setId(long id) {
        this.id = id;
    }

    public Long getUtilisateurId() {
        return utilisateurId;
    }

    public void setUtilisateurId(Long utilisateurId) {
        this.utilisateurId = utilisateurId;
    }

    public String getNom() {
        return nom;
    }

    public void setNom(String nom) {
        this.nom = nom;
    }

    public String getPrenom() {
        return prenom;
    }

    public void setPrenom(String prenom) {
        this.prenom = prenom;
    }

    public LocalDate getDateNaissance() {
        return dateNaissance;
    }

    public void setDateNaissance(LocalDate dateNaissance) {
        this.dateNaissance = dateNaissance;
    }

    public char getSexe() {
        return sexe;
    }

    public void setSexe(char sexe) {
        this.sexe = sexe;
    }

    public String getGroupeSanguin() {
        return groupeSanguin;
    }

    public void setGroupeSanguin(String groupeSanguin) {
        this.groupeSanguin = groupeSanguin;
    }

    public String getTelephone() {
        return telephone;
    }

    public void setTelephone(String telephone) {
        this.telephone = telephone;
    }

    public String getAdresse() {
        return adresse;
    }

    public void setAdresse(String adresse) {
        this.adresse = adresse;
    }

    public Long getMedecinReferentId() {
        return medecinReferentId;
    }

    public void setMedecinReferentId(Long medecinReferentId) {
        this.medecinReferentId = medecinReferentId;
    }

    public LocalDateTime getCreeLe() {
        return creeLe;
    }

    public void setCreeLe(LocalDateTime creeLe) {
        this.creeLe = creeLe;
    }
}
