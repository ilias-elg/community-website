/* =====================================================================
   Atelier 3 : Les Contrôles en Langage Transact-SQL
   Réalisé par : Amine Nfissi
   À exécuter dans SQL Server Management Studio (SSMS)
   ===================================================================== */

/* ---------------------------------------------------------------------
   Création de la base de travail
   --------------------------------------------------------------------- */
IF DB_ID('Atelier3') IS NULL
    CREATE DATABASE Atelier3;
GO
USE Atelier3;
GO

/* =====================================================================
   Exercice 1 : Afficher tous les nombres parfaits inférieurs à 1000
   Un nombre parfait est égal à la somme de ses diviseurs propres
   (ex : 6 = 1 + 2 + 3).
   Résultat attendu : 6, 28, 496
   ===================================================================== */
DECLARE @n INT, @d INT, @somme INT;
SET @n = 2;

WHILE @n < 1000
BEGIN
    SET @somme = 0;
    SET @d = 1;

    -- somme des diviseurs propres de @n
    WHILE @d <= @n / 2
    BEGIN
        IF @n % @d = 0
            SET @somme = @somme + @d;
        SET @d = @d + 1;
    END

    IF @somme = @n
        PRINT CAST(@n AS VARCHAR(10)) + ' est un nombre parfait';

    SET @n = @n + 1;
END
GO

/* =====================================================================
   Exercice 2 : Suite de Syracuse
   U0 = A
   Un+1 = Un / 2      si Un est pair
   Un+1 = 3Un + 1     si Un est impair
   Afficher les termes jusqu'à arriver à 1.
   Exemple A = 10 -> 10, 5, 16, 8, 4, 2, 1
   ===================================================================== */
DECLARE @A INT, @U INT, @rang INT, @suite VARCHAR(MAX);

SET @A = 10;            -- <== changer la valeur de A ici
SET @U = @A;
SET @rang = 0;
SET @suite = CAST(@U AS VARCHAR(20));

PRINT 'U' + CAST(@rang AS VARCHAR(10)) + ' = ' + CAST(@U AS VARCHAR(20));

WHILE @U <> 1
BEGIN
    IF @U % 2 = 0
        SET @U = @U / 2;
    ELSE
        SET @U = 3 * @U + 1;

    SET @rang = @rang + 1;
    PRINT 'U' + CAST(@rang AS VARCHAR(10)) + ' = ' + CAST(@U AS VARCHAR(20));
    SET @suite = @suite + ', ' + CAST(@U AS VARCHAR(20));
END

PRINT 'Suite complète : ' + @suite;
GO

/* =====================================================================
   Exercice 3 : Facturation mensuelle Internet d'un abonné
   Formules :
     1 : Menara simple           -> 6 dh / heure
     2 : Menara forfaitaire 20h  -> 218 dh (au-delà : 6 dh / heure)
     3 : Menara forfaitaire 40h  -> 350 dh (au-delà : 6 dh / heure)
     4 : Menara forfaitaire 100h -> 450 dh (au-delà : 6 dh / heure)
   ===================================================================== */

-- 1) Table des tarifs
IF OBJECT_ID('Abonnes', 'U') IS NOT NULL DROP TABLE Abonnes;
IF OBJECT_ID('Tarifs', 'U')  IS NOT NULL DROP TABLE Tarifs;
GO

CREATE TABLE Tarifs
(
    Code_abonnement INT           PRIMARY KEY,
    Libelle         VARCHAR(50)   NOT NULL,
    Duree_forfait   INT           NOT NULL,   -- nombre d'heures incluses
    Prix_forfait    DECIMAL(10,2) NOT NULL,   -- prix fixe du forfait
    Tarif_heure     DECIMAL(10,2) NOT NULL    -- prix d'une heure (hors forfait)
);

INSERT INTO Tarifs VALUES (1, 'Menara simple',            0,   0, 6);
INSERT INTO Tarifs VALUES (2, 'Menara forfaitaire 20h',  20, 218, 6);
INSERT INTO Tarifs VALUES (3, 'Menara forfaitaire 40h',  40, 350, 6);
INSERT INTO Tarifs VALUES (4, 'Menara forfaitaire 100h',100, 450, 6);

-- 2) Table des abonnés (type d'abonnement + durée consommée dans le mois)
CREATE TABLE Abonnes
(
    Num_abonne      INT          PRIMARY KEY,
    Nom             VARCHAR(50)  NOT NULL,
    Code_abonnement INT          NOT NULL REFERENCES Tarifs(Code_abonnement),
    Duree_conso     INT          NOT NULL    -- heures de connexion du mois
);

INSERT INTO Abonnes VALUES (1, 'Alaoui',   1, 15);
INSERT INTO Abonnes VALUES (2, 'Bennani',  2, 18);
INSERT INTO Abonnes VALUES (3, 'Chraibi',  2, 30);
INSERT INTO Abonnes VALUES (4, 'Idrissi',  3, 55);
INSERT INTO Abonnes VALUES (5, 'Tazi',     4, 90);
GO

-- 3) Programme qui affiche la facture d'un abonné
DECLARE @num INT;
SET @num = 3;           -- <== numéro de l'abonné à facturer

DECLARE @nom VARCHAR(50), @libelle VARCHAR(50), @type INT,
        @duree INT, @duree_forfait INT,
        @prix_forfait DECIMAL(10,2), @tarif_heure DECIMAL(10,2),
        @heures_sup INT, @montant_sup DECIMAL(10,2), @total DECIMAL(10,2);

SELECT @nom = A.Nom, @type = A.Code_abonnement, @duree = A.Duree_conso,
       @libelle = T.Libelle, @duree_forfait = T.Duree_forfait,
       @prix_forfait = T.Prix_forfait, @tarif_heure = T.Tarif_heure
FROM Abonnes A
JOIN Tarifs  T ON T.Code_abonnement = A.Code_abonnement
WHERE A.Num_abonne = @num;

IF @nom IS NULL
BEGIN
    PRINT 'Abonné ' + CAST(@num AS VARCHAR(10)) + ' introuvable';
END
ELSE
BEGIN
    IF @type = 1
    BEGIN
        -- Menara simple : toutes les heures sont facturées
        SET @prix_forfait = 0;
        SET @heures_sup   = @duree;
    END
    ELSE
    BEGIN
        -- Forfait : les heures au-delà du forfait sont facturées au tarif simple
        IF @duree > @duree_forfait
            SET @heures_sup = @duree - @duree_forfait;
        ELSE
            SET @heures_sup = 0;
    END

    SET @montant_sup = @heures_sup * @tarif_heure;
    SET @total       = @prix_forfait + @montant_sup;

    -- Table temporaire Facture
    IF OBJECT_ID('tempdb..#Facture') IS NOT NULL DROP TABLE #Facture;

    CREATE TABLE #Facture
    (
        Num_abonne    INT,
        Nom           VARCHAR(50),
        Abonnement    VARCHAR(50),
        Duree_conso   INT,
        Prix_forfait  DECIMAL(10,2),
        Heures_sup    INT,
        Montant_sup   DECIMAL(10,2),
        Total_a_payer DECIMAL(10,2)
    );

    INSERT INTO #Facture
    VALUES (@num, @nom, @libelle, @duree, @prix_forfait,
            @heures_sup, @montant_sup, @total);

    SELECT * FROM #Facture;

    PRINT '========== FACTURE ==========';
    PRINT 'Abonné         : ' + CAST(@num AS VARCHAR(10)) + ' - ' + @nom;
    PRINT 'Abonnement     : ' + @libelle;
    PRINT 'Durée consommée: ' + CAST(@duree AS VARCHAR(10)) + ' h';
    PRINT 'Forfait        : ' + CAST(@prix_forfait AS VARCHAR(20)) + ' dh';
    PRINT 'Heures en plus : ' + CAST(@heures_sup AS VARCHAR(10)) + ' h x '
                              + CAST(@tarif_heure AS VARCHAR(20)) + ' dh = '
                              + CAST(@montant_sup AS VARCHAR(20)) + ' dh';
    PRINT 'TOTAL A PAYER  : ' + CAST(@total AS VARCHAR(20)) + ' dh';

    DROP TABLE #Facture;
END
GO

/* Variante : facture de tous les abonnés en une seule requête */
SELECT A.Num_abonne, A.Nom, T.Libelle, A.Duree_conso,
       CASE WHEN A.Code_abonnement = 1 THEN A.Duree_conso * T.Tarif_heure
            ELSE T.Prix_forfait +
                 CASE WHEN A.Duree_conso > T.Duree_forfait
                      THEN (A.Duree_conso - T.Duree_forfait) * T.Tarif_heure
                      ELSE 0 END
       END AS Total_a_payer
FROM Abonnes A
JOIN Tarifs  T ON T.Code_abonnement = A.Code_abonnement;
GO
