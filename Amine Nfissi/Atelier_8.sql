/* =====================================================================
   Atelier 8 : Contraintes (types utilisateur, règles, valeurs par défaut)
   Réalisé par : Amine Nfissi
   À exécuter dans SQL Server Management Studio (SSMS)

   Ce script crée sa propre base "Atelier8" avec une table Produits,
   pour être indépendant des autres ateliers.
   ===================================================================== */
USE master;
GO
IF DB_ID('Atelier8') IS NULL
    CREATE DATABASE Atelier8;
GO
USE Atelier8;
GO

-- Nettoyage (pour pouvoir relancer le script)
IF OBJECT_ID('statutProduit', 'U') IS NOT NULL DROP TABLE statutProduit;
IF OBJECT_ID('Produits', 'U')      IS NOT NULL DROP TABLE Produits;
IF EXISTS (SELECT 1 FROM sys.types WHERE name = 'tstatutproduit' AND rule_object_id <> 0)
    EXEC sp_unbindrule 'tstatutproduit';
IF OBJECT_ID('r_statut', 'R')     IS NOT NULL DROP RULE r_statut;
IF OBJECT_ID('r_statut_col', 'R') IS NOT NULL DROP RULE r_statut_col;
IF TYPE_ID('tstatutproduit')      IS NOT NULL DROP TYPE tstatutproduit;
GO

-- Table des produits (référencée à la question 6)
CREATE TABLE Produits
(
    Product_ID  INT          PRIMARY KEY,
    ProductName VARCHAR(50)  NOT NULL,
    UnitPrice   MONEY
);
INSERT INTO Produits VALUES (1, 'Chai',     18);
INSERT INTO Produits VALUES (2, 'Chang',    19);
INSERT INTO Produits VALUES (3, 'Aniseed',  10);
INSERT INTO Produits VALUES (4, 'Tofu',     23.25);
INSERT INTO Produits VALUES (5, 'Ikura',    31);
GO

/* ---------------------------------------------------------------------
   1. Définir un type tstatutproduit sur 7 caractères
   --------------------------------------------------------------------- */
EXEC sp_addtype 'tstatutproduit', 'varchar(7)', 'NULL';
-- équivalent : CREATE TYPE tstatutproduit FROM VARCHAR(7) NULL;
GO

/* ---------------------------------------------------------------------
   2. Règle : seules les valeurs 'bon', 'moyen' et 'mauvais' sont possibles
   --------------------------------------------------------------------- */
CREATE RULE r_statut
AS @valeur IN ('bon', 'moyen', 'mauvais');
GO

/* ---------------------------------------------------------------------
   3. Associer cette règle au type tstatutproduit
   --------------------------------------------------------------------- */
EXEC sp_bindrule 'r_statut', 'tstatutproduit';
GO

/* ---------------------------------------------------------------------
   4. Créer la table statutProduit(P_ID, P_nb_cmd, P_statut, datePre)
   a- Définir la contrainte au moment de la création (CHECK)
   --------------------------------------------------------------------- */
CREATE TABLE statutProduit
(
    P_ID     INT  NOT NULL PRIMARY KEY,
    P_nb_cmd INT,
    P_statut tstatutproduit
        CONSTRAINT ck_P_statut CHECK (P_statut IN ('bon', 'moyen', 'mauvais')),
    datePre  DATE
);
GO

-- b- Vérifier la contrainte en insérant des produits
INSERT INTO statutProduit VALUES (1, 4, 'bon',     '2027-01-01');  -- OK
INSERT INTO statutProduit VALUES (2, 2, 'moyen',   '2027-06-01');  -- OK
INSERT INTO statutProduit VALUES (3, 1, 'parfait', '2027-03-01');  -- ERREUR (contrainte CHECK)
GO
SELECT * FROM statutProduit;
GO

-- c- Définir la contrainte par l'ajout d'une règle
--    On supprime la contrainte CHECK puis on lie une règle à la colonne
ALTER TABLE statutProduit DROP CONSTRAINT ck_P_statut;
GO
CREATE RULE r_statut_col
AS @statut IN ('bon', 'moyen', 'mauvais');
GO
EXEC sp_bindrule 'r_statut_col', 'statutProduit.P_statut';
GO

-- d- Vérifier la règle en insérant des produits
INSERT INTO statutProduit VALUES (3, 0, 'mauvais', '2027-02-01');  -- OK
INSERT INTO statutProduit VALUES (4, 3, 'nul',     '2027-02-01');  -- ERREUR (règle r_statut_col)
GO
SELECT * FROM statutProduit;
GO

/* ---------------------------------------------------------------------
   5. La date de péremption (datePre) est par défaut
      la date d'aujourd'hui + 1 an
   --------------------------------------------------------------------- */
ALTER TABLE statutProduit
    ADD CONSTRAINT df_datePre DEFAULT (DATEADD(YEAR, 1, GETDATE())) FOR datePre;
GO
-- Vérification : datePre = aujourd'hui + 1 an
INSERT INTO statutProduit (P_ID, P_nb_cmd, P_statut) VALUES (4, 1, 'bon');
SELECT * FROM statutProduit WHERE P_ID = 4;
GO

/* ---------------------------------------------------------------------
   6. Règles de gestion
   - P_ID fait référence à l'identificateur du produit de la table Produits
   - Le nombre de commandes d'un produit est initialement 0
   --------------------------------------------------------------------- */
ALTER TABLE statutProduit
    ADD CONSTRAINT fk_statut_produit
    FOREIGN KEY (P_ID) REFERENCES Produits(Product_ID);
GO
ALTER TABLE statutProduit
    ADD CONSTRAINT df_P_nb_cmd DEFAULT 0 FOR P_nb_cmd;
GO

-- Vérifications
INSERT INTO statutProduit (P_ID, P_statut) VALUES (5, 'moyen');    -- OK : P_nb_cmd = 0, datePre = +1 an
INSERT INTO statutProduit (P_ID, P_statut) VALUES (99, 'bon');     -- ERREUR : produit 99 inexistant (FK)
GO
SELECT * FROM statutProduit;
GO
