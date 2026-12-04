/* =====================================================================
   Atelier 6-7 : - Procédures stockées (Partie 2) : gestion des erreurs
                   et code de retour
                 - Contraintes (types, règles, valeurs par défaut)
   Réalisé par : Amine Nfissi
   À exécuter dans SQL Server Management Studio (SSMS)

   Prérequis : base exemple Northwind installée.
   ===================================================================== */
USE Northwind;
GO

/* #####################################################################
   PARTIE A : PROCÉDURES STOCKÉES - PARTIE 2
   ##################################################################### */

/* =====================================================================
   Exercice 1 : Gestion des erreurs dans les procédures stockées
   ---------------------------------------------------------------------
   Q1. Intérêt de la variable @@ERROR :
       @@ERROR contient le numéro de l'erreur provoquée par la DERNIÈRE
       instruction T-SQL exécutée (0 si elle a réussi). Elle est remise
       à zéro après chaque instruction : il faut donc la tester (ou la
       sauvegarder dans une variable) juste après l'instruction à
       contrôler. Elle permet de détecter un échec (violation de clé,
       de contrainte, ...) et de réagir : annuler une transaction,
       renvoyer un message, un code de retour, etc.

   Q2. Description de sp_addmessage :
       Procédure système qui ajoute un message d'erreur personnalisé
       dans la table sys.messages (base master).
       Syntaxe :
         sp_addmessage @msgnum   = numéro   (>= 50001),
                       @severity = gravité  (1 à 25),
                       @msgtext  = 'texte du message (%s, %d ...)',
                       @lang     = 'langue',
                       @with_log = 'TRUE' | 'FALSE',
                       @replace  = 'replace'
       Le message peut ensuite être levé par RAISERROR(numéro, gravité, état, args).
       (Nécessite le rôle sysadmin ou serveradmin. La version us_english
        doit être ajoutée avant une éventuelle version dans une autre langue.)
   ===================================================================== */

-- Q3. Création des messages d'erreur personnalisés
EXEC sp_addmessage @msgnum = 50001, @severity = 16,
     @msgtext = N'Erreur : le client %s n''existe pas, le téléphone n''a pas été modifié.',
     @lang = 'us_english', @replace = 'replace';

EXEC sp_addmessage @msgnum = 50002, @severity = 16,
     @msgtext = N'Erreur : la modification du téléphone du client %s a échoué.',
     @lang = 'us_english', @replace = 'replace';
GO

-- Vérification
SELECT message_id, severity, text FROM sys.messages WHERE message_id IN (50001, 50002);
GO

-- Q4. Procédure qui modifie le téléphone d'un client
IF OBJECT_ID('ps_ModifierTelephone', 'P') IS NOT NULL DROP PROCEDURE ps_ModifierTelephone;
GO
CREATE PROCEDURE ps_ModifierTelephone
    @CustomerID NCHAR(5),
    @Phone      NVARCHAR(24)
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @err INT;

    -- Client inexistant -> message personnalisé 50001
    IF NOT EXISTS (SELECT 1 FROM Customers WHERE CustomerID = @CustomerID)
    BEGIN
        RAISERROR (50001, 16, 1, @CustomerID);
        RETURN 1;
    END

    UPDATE Customers
    SET Phone = @Phone
    WHERE CustomerID = @CustomerID;

    SET @err = @@ERROR;          -- sauvegarde immédiate de @@ERROR
    IF @err <> 0
    BEGIN
        RAISERROR (50002, 16, 1, @CustomerID);
        RETURN 2;
    END

    PRINT 'Téléphone du client ' + @CustomerID + ' modifié avec succès.';
    RETURN 0;
END
GO

-- Tests
EXEC ps_ModifierTelephone 'ALFKI', '030-0074322';   -- succès
EXEC ps_ModifierTelephone 'XXXXX', '0600000000';    -- erreur 50001
SELECT CustomerID, CompanyName, Phone FROM Customers WHERE CustomerID = 'ALFKI';
GO

/* =====================================================================
   Exercice 2 : Utilisation du code de retour
   ===================================================================== */

/* ---------------------------------------------------------------------
   2.1 Procédure d'ajout d'un nouveau client sous forme de transaction
       Retourne 0 si l'ajout réussit, 1 sinon.
   --------------------------------------------------------------------- */
IF OBJECT_ID('ps_AjouterClient', 'P') IS NOT NULL DROP PROCEDURE ps_AjouterClient;
GO
CREATE PROCEDURE ps_AjouterClient
    @CustomerID  NCHAR(5),
    @CompanyName NVARCHAR(40),
    @ContactName NVARCHAR(30) = NULL,
    @City        NVARCHAR(15) = NULL,
    @Country     NVARCHAR(15) = NULL,
    @Phone       NVARCHAR(24) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @err INT;

    BEGIN TRANSACTION;

    INSERT INTO Customers (CustomerID, CompanyName, ContactName, City, Country, Phone)
    VALUES (@CustomerID, @CompanyName, @ContactName, @City, @Country, @Phone);

    SET @err = @@ERROR;
    IF @err <> 0
    BEGIN
        ROLLBACK TRANSACTION;
        PRINT 'Echec de l''ajout du client ' + @CustomerID;
        RETURN 1;
    END

    COMMIT TRANSACTION;
    PRINT 'Client ' + @CustomerID + ' ajouté avec succès.';
    RETURN 0;
END
GO

-- Tests
DELETE FROM Customers WHERE CustomerID = 'NFISS';   -- pour pouvoir relancer le script

DECLARE @ret INT;
EXEC @ret = ps_AjouterClient 'NFISS', 'Nfissi SARL', 'Amine Nfissi', 'Casablanca', 'Maroc', '0522000000';
PRINT 'Code retour (1er ajout) = ' + CAST(@ret AS VARCHAR(5));    -- 0

EXEC @ret = ps_AjouterClient 'NFISS', 'Doublon SARL';             -- clé déjà existante
PRINT 'Code retour (doublon)   = ' + CAST(@ret AS VARCHAR(5));    -- 1
GO

/* ---------------------------------------------------------------------
   2.2 Procédure orderCount : compte le nombre de commandes non
       satisfaites (non livrées : ShippedDate IS NULL) d'un client.
       Retourne 1 si le client a au moins une commande non satisfaite,
       0 sinon.
   --------------------------------------------------------------------- */
IF OBJECT_ID('orderCount', 'P') IS NOT NULL DROP PROCEDURE orderCount;
GO
CREATE PROCEDURE orderCount
    @CustomerID NCHAR(5),
    @NbCommandes INT = NULL OUTPUT
AS
BEGIN
    SET NOCOUNT ON;

    SELECT @NbCommandes = COUNT(*)
    FROM Orders
    WHERE CustomerID = @CustomerID
      AND ShippedDate IS NULL;

    IF @NbCommandes > 0
        RETURN 1;
    ELSE
        RETURN 0;
END
GO

-- Tests : affiche l'état pour quelques clients
DECLARE @etat INT, @nb INT;

EXEC @etat = orderCount 'ALFKI', @nb OUTPUT;
PRINT 'ALFKI : ' + CAST(@nb AS VARCHAR(5)) + ' commande(s) non satisfaite(s) -> état ' + CAST(@etat AS VARCHAR(2));

EXEC @etat = orderCount 'RICAR', @nb OUTPUT;
PRINT 'RICAR : ' + CAST(@nb AS VARCHAR(5)) + ' commande(s) non satisfaite(s) -> état ' + CAST(@etat AS VARCHAR(2));
GO

-- Liste des clients ayant des commandes non satisfaites (pour vérifier)
SELECT CustomerID, COUNT(*) AS Nb_non_satisfaites
FROM Orders WHERE ShippedDate IS NULL
GROUP BY CustomerID;
GO


/* #####################################################################
   PARTIE B : ATELIER 6 - CONTRAINTES
   ##################################################################### */

-- Nettoyage (permet de relancer le script plusieurs fois)
IF OBJECT_ID('statutProduit', 'U') IS NOT NULL DROP TABLE statutProduit;
IF EXISTS (SELECT 1 FROM sys.types WHERE name = 'tstatutproduit' AND rule_object_id <> 0)
    EXEC sp_unbindrule 'tstatutproduit';
IF OBJECT_ID('r_statut', 'R')      IS NOT NULL DROP RULE r_statut;
IF OBJECT_ID('r_statut_col', 'R')  IS NOT NULL DROP RULE r_statut_col;
IF OBJECT_ID('d_nb_cmd', 'D')      IS NOT NULL DROP DEFAULT d_nb_cmd;
IF TYPE_ID('tstatutproduit')       IS NOT NULL DROP TYPE tstatutproduit;
GO

-- 1. Définir un type tstatutproduit sur 7 caractères
EXEC sp_addtype 'tstatutproduit', 'varchar(7)', 'NULL';
-- (équivalent moderne : CREATE TYPE tstatutproduit FROM VARCHAR(7) NULL;)
GO

-- 2. Règle : seules les valeurs 'bon', 'moyen' et 'mauvais' sont permises
CREATE RULE r_statut
AS @valeur IN ('bon', 'moyen', 'mauvais');
GO

-- 3. Associer la règle au type tstatutproduit
EXEC sp_bindrule 'r_statut', 'tstatutproduit';
GO

-- 4 + 5. Créer la table statutProduit en définissant la contrainte
--        au moment de la création (contrainte CHECK)
CREATE TABLE statutProduit
(
    product_ID     INT            NOT NULL PRIMARY KEY,
    Product_nb_cmd INT,
    Pro_statut     tstatutproduit
        CONSTRAINT ck_statut CHECK (Pro_statut IN ('bon', 'moyen', 'mauvais'))
);
GO

-- 6. Vérifier la contrainte en insérant des produits
INSERT INTO statutProduit VALUES (1, 5, 'bon');        -- OK
INSERT INTO statutProduit VALUES (2, 3, 'moyen');      -- OK
INSERT INTO statutProduit VALUES (3, 0, 'mauvais');    -- OK
INSERT INTO statutProduit VALUES (4, 1, 'super');      -- ERREUR : viole ck_statut / la règle
GO
SELECT * FROM statutProduit;
GO

-- 7. Définir la contrainte par l'ajout d'une règle
--    On supprime la contrainte CHECK et on lie une règle directement
--    à la colonne Pro_statut.
ALTER TABLE statutProduit DROP CONSTRAINT ck_statut;
GO
CREATE RULE r_statut_col
AS @statut IN ('bon', 'moyen', 'mauvais');
GO
EXEC sp_bindrule 'r_statut_col', 'statutProduit.Pro_statut';
GO

-- 8. Vérifier la règle en insérant des produits
INSERT INTO statutProduit VALUES (4, 2, 'bon');        -- OK
INSERT INTO statutProduit VALUES (5, 7, 'excellent');  -- ERREUR : conflit avec la règle r_statut_col
GO
SELECT * FROM statutProduit;
GO

-- 9. Règles de gestion
-- a. product_ID fait référence à l'identificateur du produit (table Products)
ALTER TABLE statutProduit
    ADD CONSTRAINT fk_statut_produit
    FOREIGN KEY (product_ID) REFERENCES Products(ProductID);
GO

-- b. Le nombre de commandes d'un produit est initialement 0
ALTER TABLE statutProduit
    ADD CONSTRAINT df_nb_cmd DEFAULT 0 FOR Product_nb_cmd;
GO
--    (Autre méthode avec un objet DEFAULT lié à la colonne :
--       CREATE DEFAULT d_nb_cmd AS 0;
--       EXEC sp_bindefault 'd_nb_cmd', 'statutProduit.Product_nb_cmd';
--     mais une colonne ne peut avoir qu'une seule valeur par défaut.)

-- Vérification
INSERT INTO statutProduit (product_ID, Pro_statut) VALUES (10, 'moyen');  -- nb_cmd = 0
INSERT INTO statutProduit (product_ID, Pro_statut) VALUES (9999, 'bon');  -- ERREUR : produit inexistant (FK)
GO
SELECT * FROM statutProduit;
GO
