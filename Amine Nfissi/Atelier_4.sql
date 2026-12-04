/* =====================================================================
   Atelier 4 : Les fonctions UDF (User Defined Functions)
   Réalisé par : Amine Nfissi
   À exécuter dans SQL Server Management Studio (SSMS)

   Prérequis : la base exemple Northwind doit être installée
   (script instnwnd.sql de Microsoft, dépôt "sql-server-samples").
   La base GestForm est créée plus bas dans ce fichier.
   ===================================================================== */

/* #####################################################################
   PARTIE 1 : Base Northwind (questions 1 à 5)
   ##################################################################### */
USE Northwind;
GO

/* ---------------------------------------------------------------------
   1. Fonction qui convertit un entier entre 1 et 7 en jour
      1 -> Lundi, 2 -> Mardi, ...
   --------------------------------------------------------------------- */
IF OBJECT_ID('dbo.fn_JourSemaine') IS NOT NULL DROP FUNCTION dbo.fn_JourSemaine;
GO
CREATE FUNCTION dbo.fn_JourSemaine (@num INT)
RETURNS VARCHAR(20)
AS
BEGIN
    DECLARE @jour VARCHAR(20);
    SET @jour = CASE @num
                    WHEN 1 THEN 'Lundi'
                    WHEN 2 THEN 'Mardi'
                    WHEN 3 THEN 'Mercredi'
                    WHEN 4 THEN 'Jeudi'
                    WHEN 5 THEN 'Vendredi'
                    WHEN 6 THEN 'Samedi'
                    WHEN 7 THEN 'Dimanche'
                    ELSE 'Numéro invalide'
                END;
    RETURN @jour;
END
GO
-- Test
SELECT dbo.fn_JourSemaine(1) AS J1, dbo.fn_JourSemaine(5) AS J5,
       dbo.fn_JourSemaine(7) AS J7, dbo.fn_JourSemaine(9) AS J9;
GO

/* ---------------------------------------------------------------------
   2. Fonction qui retourne le nombre de jours entre deux dates
   --------------------------------------------------------------------- */
IF OBJECT_ID('dbo.fn_NbJours') IS NOT NULL DROP FUNCTION dbo.fn_NbJours;
GO
CREATE FUNCTION dbo.fn_NbJours (@date1 DATETIME, @date2 DATETIME)
RETURNS INT
AS
BEGIN
    RETURN ABS(DATEDIFF(DAY, @date1, @date2));
END
GO
-- Tests
SELECT dbo.fn_NbJours('2024-01-01', '2024-12-31') AS NbJours;   -- 365
SELECT TOP 5 OrderID, OrderDate, ShippedDate,
       dbo.fn_NbJours(OrderDate, ShippedDate) AS Jours_livraison
FROM Orders
WHERE ShippedDate IS NOT NULL;
GO

/* ---------------------------------------------------------------------
   3. Fonction qui retourne le nom d'un produit dont le numéro
      est passé en paramètre
   --------------------------------------------------------------------- */
IF OBJECT_ID('dbo.fn_NomProduit') IS NOT NULL DROP FUNCTION dbo.fn_NomProduit;
GO
CREATE FUNCTION dbo.fn_NomProduit (@ProductID INT)
RETURNS NVARCHAR(40)
AS
BEGIN
    DECLARE @nom NVARCHAR(40);
    SELECT @nom = ProductName FROM Products WHERE ProductID = @ProductID;
    RETURN @nom;    -- NULL si le produit n'existe pas
END
GO
-- Test
SELECT dbo.fn_NomProduit(1) AS Produit1, dbo.fn_NomProduit(10) AS Produit10;
GO

/* ---------------------------------------------------------------------
   4. Fonction qui retourne l'écart des prix des produits
      (prix le plus élevé - prix le plus bas)
   --------------------------------------------------------------------- */
IF OBJECT_ID('dbo.fn_EcartPrix') IS NOT NULL DROP FUNCTION dbo.fn_EcartPrix;
GO
CREATE FUNCTION dbo.fn_EcartPrix ()
RETURNS MONEY
AS
BEGIN
    DECLARE @ecart MONEY;
    SELECT @ecart = MAX(UnitPrice) - MIN(UnitPrice) FROM Products;
    RETURN @ecart;
END
GO
-- Test
SELECT dbo.fn_EcartPrix() AS Ecart_des_prix;
GO

/* ---------------------------------------------------------------------
   5. Fonction qui retourne dans une table les références des produits
      et les prix TTC associés (fonction table en ligne)
      Le taux de TVA est passé en paramètre (ex : 20 pour 20 %)
   --------------------------------------------------------------------- */
IF OBJECT_ID('dbo.fn_PrixTTC') IS NOT NULL DROP FUNCTION dbo.fn_PrixTTC;
GO
CREATE FUNCTION dbo.fn_PrixTTC (@TauxTVA DECIMAL(5,2))
RETURNS TABLE
AS
RETURN
(
    SELECT ProductID,
           ProductName,
           UnitPrice                                    AS Prix_HT,
           CAST(UnitPrice * (1 + @TauxTVA / 100) AS MONEY) AS Prix_TTC
    FROM Products
);
GO
-- Test (TVA 20 %)
SELECT * FROM dbo.fn_PrixTTC(20) ORDER BY ProductID;
GO


/* #####################################################################
   PARTIE 2 : Base GestForm (questions 6 à 8)
   Création de la base à partir du MCD et des données de l'annexe
   ##################################################################### */
USE master;
GO
IF DB_ID('GestForm') IS NULL
    CREATE DATABASE GestForm;
GO
USE GestForm;
GO

IF OBJECT_ID('Suivre', 'U')    IS NOT NULL DROP TABLE Suivre;
IF OBJECT_ID('Employe', 'U')   IS NOT NULL DROP TABLE Employe;
IF OBJECT_ID('Formation', 'U') IS NOT NULL DROP TABLE Formation;
IF OBJECT_ID('Service', 'U')   IS NOT NULL DROP TABLE Service;
IF OBJECT_ID('Categorie', 'U') IS NOT NULL DROP TABLE Categorie;
GO

CREATE TABLE Categorie
(
    Code_categorie INT         PRIMARY KEY,
    Nom_categorie  VARCHAR(50) NOT NULL
);

CREATE TABLE Service
(
    Code_service VARCHAR(5)  PRIMARY KEY,
    Nom_service  VARCHAR(50) NOT NULL
);

CREATE TABLE Employe
(
    Code_employe   INT         PRIMARY KEY,
    Nom_employe    VARCHAR(50) NOT NULL,
    Prenom_employe VARCHAR(50),
    Age_employe    INT,
    Code_service   VARCHAR(5)  NOT NULL REFERENCES Service(Code_service),
    Code_categorie INT         NOT NULL REFERENCES Categorie(Code_categorie)
);

CREATE TABLE Formation
(
    Num_format     INT          PRIMARY KEY,
    Libelle_format VARCHAR(100) NOT NULL,
    Date_debut     DATE         NOT NULL,
    Duree          INT          NOT NULL,   -- durée en jours
    Lieu           VARCHAR(50)
);

CREATE TABLE Suivre
(
    Code_employe INT NOT NULL REFERENCES Employe(Code_employe),
    Num_format   INT NOT NULL REFERENCES Formation(Num_format),
    PRIMARY KEY (Code_employe, Num_format)
);
GO

INSERT INTO Categorie VALUES (1, 'CADRE');
INSERT INTO Categorie VALUES (2, 'AGENT DE MAITRISE');
INSERT INTO Categorie VALUES (3, 'EMPLOYE');

INSERT INTO Service VALUES ('S1', 'Financier');
INSERT INTO Service VALUES ('S2', 'Informatique');
INSERT INTO Service VALUES ('S3', 'Commercial');
INSERT INTO Service VALUES ('S4', 'Ressources humaines');

INSERT INTO Employe VALUES (123, 'MARTIN',  'Gilles',   42, 'S1', 1);
INSERT INTO Employe VALUES (148, 'BALLOIS', 'Jean',     54, 'S1', 2);
INSERT INTO Employe VALUES (156, 'LAURENT', 'Jacques',  36, 'S2', 3);
INSERT INTO Employe VALUES (178, 'VARIN',   'Alex',     26, 'S3', 2);
INSERT INTO Employe VALUES (189, 'FORMOIS', 'Isabelle', 48, 'S2', 1);
INSERT INTO Employe VALUES (201, 'PAPIN',   'Albert',   32, 'S4', 1);
INSERT INTO Employe VALUES (215, 'LAMI',    'Nadine',   57, 'S4', 3);

INSERT INTO Formation VALUES (1562, 'Tableur Excel',            '2004-02-18',  4, 'Fort-de-France');
INSERT INTO Formation VALUES (1563, 'Motivation',               '2004-03-03', 21, 'Lamentin');
INSERT INTO Formation VALUES (1564, 'Base de données',          '2004-01-13',  5, 'Fort-de-France');
INSERT INTO Formation VALUES (1565, 'Analyse transactionnelle', '2004-02-20', 10, 'Lamentin');
INSERT INTO Formation VALUES (1566, 'Animer une réunion',       '2003-06-16',  8, 'Fort-de-France');
INSERT INTO Formation VALUES (1567, 'Gestion commerciale',      '2003-09-01', 10, 'Fort-de-France');

INSERT INTO Suivre VALUES (123, 1562);
INSERT INTO Suivre VALUES (123, 1564);
INSERT INTO Suivre VALUES (148, 1565);
INSERT INTO Suivre VALUES (156, 1562);
INSERT INTO Suivre VALUES (156, 1566);
INSERT INTO Suivre VALUES (178, 1563);
INSERT INTO Suivre VALUES (201, 1562);
INSERT INTO Suivre VALUES (215, 1563);
INSERT INTO Suivre VALUES (201, 1564);
INSERT INTO Suivre VALUES (156, 1567);
INSERT INTO Suivre VALUES (215, 1567);
GO

/* ---------------------------------------------------------------------
   6. Fonction qui retourne dans une table la liste des formations
      assurées dans un service (suivies par les employés du service)
   --------------------------------------------------------------------- */
IF OBJECT_ID('dbo.fn_FormationsService') IS NOT NULL DROP FUNCTION dbo.fn_FormationsService;
GO
CREATE FUNCTION dbo.fn_FormationsService (@Code_service VARCHAR(5))
RETURNS TABLE
AS
RETURN
(
    SELECT DISTINCT F.Num_format, F.Libelle_format, F.Date_debut, F.Duree, F.Lieu
    FROM Formation F
    JOIN Suivre    S ON S.Num_format   = F.Num_format
    JOIN Employe   E ON E.Code_employe = S.Code_employe
    WHERE E.Code_service = @Code_service
);
GO
-- Tests
SELECT * FROM dbo.fn_FormationsService('S2');   -- 1562, 1566, 1567
SELECT * FROM dbo.fn_FormationsService('S4');   -- 1562, 1563, 1564, 1567
GO

/* ---------------------------------------------------------------------
   7. Supplément par jour de formation selon la catégorie :
        Cadre (1) : 100 dh   Agent de maîtrise (2) : 50 dh   Employé (3) : 20 dh
      Fonction qui retourne le supplément à payer par un employé
   --------------------------------------------------------------------- */
IF OBJECT_ID('dbo.fn_Supplement') IS NOT NULL DROP FUNCTION dbo.fn_Supplement;
GO
CREATE FUNCTION dbo.fn_Supplement (@Code_employe INT)
RETURNS DECIMAL(10,2)
AS
BEGIN
    DECLARE @tarif_jour DECIMAL(10,2), @nb_jours INT;

    SELECT @tarif_jour = CASE Code_categorie
                             WHEN 1 THEN 100
                             WHEN 2 THEN 50
                             WHEN 3 THEN 20
                             ELSE 0
                         END
    FROM Employe
    WHERE Code_employe = @Code_employe;

    SELECT @nb_jours = ISNULL(SUM(F.Duree), 0)
    FROM Suivre S
    JOIN Formation F ON F.Num_format = S.Num_format
    WHERE S.Code_employe = @Code_employe;

    RETURN ISNULL(@tarif_jour, 0) * @nb_jours;
END
GO
-- Tests
SELECT dbo.fn_Supplement(123) AS Supplement_123;   -- cadre, 4+5 j   = 900
SELECT dbo.fn_Supplement(156) AS Supplement_156;   -- employé, 4+8+10 = 440
SELECT Code_employe, Nom_employe, dbo.fn_Supplement(Code_employe) AS Supplement
FROM Employe;
GO

/* ---------------------------------------------------------------------
   8. Fonction qui retourne une table contenant les formations,
      leurs dates de début et de fin (fonction table multi-instructions)
      Date de fin = date de début + durée - 1
      (une formation de 4 jours commençant le 18 finit le 21)
   --------------------------------------------------------------------- */
IF OBJECT_ID('dbo.fn_FormationsDates') IS NOT NULL DROP FUNCTION dbo.fn_FormationsDates;
GO
CREATE FUNCTION dbo.fn_FormationsDates ()
RETURNS @Resultat TABLE
(
    Num_format     INT,
    Libelle_format VARCHAR(100),
    Date_debut     DATE,
    Date_fin       DATE
)
AS
BEGIN
    INSERT INTO @Resultat
    SELECT Num_format, Libelle_format, Date_debut,
           DATEADD(DAY, Duree - 1, Date_debut)
    FROM Formation;

    RETURN;
END
GO
-- Test
SELECT * FROM dbo.fn_FormationsDates() ORDER BY Date_debut;
GO
