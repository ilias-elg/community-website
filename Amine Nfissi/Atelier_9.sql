/* =====================================================================
   Atelier 9 : Les triggers en SQL Server
   Réalisé par : Amine Nfissi
   À exécuter dans SQL Server Management Studio (SSMS)

   Remarque : quand un trigger fait ROLLBACK, le lot (batch) en cours
   est annulé. C'est pourquoi chaque test qui doit échouer est placé
   dans son propre lot (séparé par GO).
   ===================================================================== */

/* =====================================================================
   0. Implémenter la base de données et saisir les informations
   ===================================================================== */
USE master;
GO
IF DB_ID('Atelier9') IS NULL
    CREATE DATABASE Atelier9;
GO
USE Atelier9;
GO

IF OBJECT_ID('EMP', 'U')      IS NOT NULL DROP TABLE EMP;
IF OBJECT_ID('DEPT', 'U')     IS NOT NULL DROP TABLE DEPT;
IF OBJECT_ID('SALGRADE', 'U') IS NOT NULL DROP TABLE SALGRADE;
GO

CREATE TABLE DEPT
(
    DEPTNO INT          PRIMARY KEY,
    DNAME  VARCHAR(14)  NOT NULL,
    LOC    VARCHAR(13),
    NBEMP  INT          NOT NULL DEFAULT 0
);

CREATE TABLE EMP
(
    EMPNO    INT          PRIMARY KEY,
    ENAME    VARCHAR(10)  NOT NULL,
    JOB      VARCHAR(9),
    MGR      INT          NULL REFERENCES EMP(EMPNO),
    HIREDATE DATE,
    SAL      DECIMAL(7,2),
    COMM     DECIMAL(7,2),
    DEPTNO   INT          REFERENCES DEPT(DEPTNO)
);

CREATE TABLE SALGRADE
(
    GRADE INT PRIMARY KEY,
    LOSAL DECIMAL(7,2),
    HISAL DECIMAL(7,2)
);
GO

INSERT INTO DEPT (DEPTNO, DNAME, LOC) VALUES (10, 'ACCOUNTING', 'NEW YORK');
INSERT INTO DEPT (DEPTNO, DNAME, LOC) VALUES (20, 'RESEARCH',   'DALLAS');
INSERT INTO DEPT (DEPTNO, DNAME, LOC) VALUES (30, 'SALES',      'CHICAGO');
INSERT INTO DEPT (DEPTNO, DNAME, LOC) VALUES (40, 'OPERATIONS', 'BOSTON');

INSERT INTO SALGRADE VALUES (1,  700, 1200);
INSERT INTO SALGRADE VALUES (2, 1201, 1400);
INSERT INTO SALGRADE VALUES (3, 1401, 2000);
INSERT INTO SALGRADE VALUES (4, 2001, 3000);
INSERT INTO SALGRADE VALUES (5, 3001, 9999);

-- Les chefs sont insérés avant leurs subordonnés (clé étrangère MGR).
-- FORD (7902), chef de SMITH, n'apparaît pas dans l'énoncé : on l'ajoute
-- (données standard de la table EMP) pour respecter la référence MGR.
INSERT INTO EMP VALUES (7839, 'KING',   'PRESIDENT', NULL, '1981-11-17', 5000, NULL, 10);
INSERT INTO EMP VALUES (7566, 'JONES',  'MANAGER',   7839, '1981-04-02', 2975, NULL, 20);
INSERT INTO EMP VALUES (7698, 'BLAKE',  'MANAGER',   7839, '1981-05-01', 2850, NULL, 30);
INSERT INTO EMP VALUES (7782, 'CLARK',  'MANAGER',   7839, '1981-06-09', 2450, NULL, 10);
INSERT INTO EMP VALUES (7788, 'SCOTT',  'ANALYST',   7566, '1987-04-19', 3000, NULL, 20);
INSERT INTO EMP VALUES (7902, 'FORD',   'ANALYST',   7566, '1981-12-03', 3000, NULL, 20);
INSERT INTO EMP VALUES (7369, 'SMITH',  'CLERK',     7902, '1980-12-17',  800, NULL, 20);
INSERT INTO EMP VALUES (7499, 'ALLEN',  'SALESMAN',  7698, '1981-02-20', 1600,  300, 30);
INSERT INTO EMP VALUES (7521, 'WARD',   'SALESMAN',  7698, '1981-02-22', 1250,  500, 30);
INSERT INTO EMP VALUES (7654, 'MARTIN', 'SALESMAN',  7698, '1981-09-28', 1250, 1400, 30);
INSERT INTO EMP VALUES (7844, 'TURNER', 'SALESMAN',  7698, '1981-09-08', 1500,    0, 30);
INSERT INTO EMP VALUES (7876, 'ADAMS',  'CLERK',     7788, '1987-05-23', 1100, NULL, 20);
GO

-- Initialisation de NBEMP avec le nombre réel d'employés par département
UPDATE DEPT
SET NBEMP = (SELECT COUNT(*) FROM EMP WHERE EMP.DEPTNO = DEPT.DEPTNO);
GO
SELECT * FROM DEPT;    -- 10 : 2   20 : 5   30 : 5   40 : 0
GO

/* =====================================================================
   1. Trigger : « Le salaire d'un employé ne peut pas diminuer »
      Se déclenche sur modification et compare, pour chaque ligne,
      la nouvelle valeur (inserted) à l'ancienne (deleted).
   ===================================================================== */
CREATE TRIGGER trg_SalaireNeDiminuePas
ON EMP
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF UPDATE(SAL)
    BEGIN
        IF EXISTS (SELECT 1
                   FROM inserted i
                   JOIN deleted  d ON d.EMPNO = i.EMPNO
                   WHERE i.SAL < d.SAL)
        BEGIN
            RAISERROR ('Le salaire d''un employé ne peut pas diminuer.', 16, 1);
            ROLLBACK TRANSACTION;
            RETURN;
        END
    END
END
GO

-- Expérience : diminuer le salaire de SMITH (800 -> 700) => refusé
UPDATE EMP SET SAL = 700 WHERE EMPNO = 7369;
GO
SELECT EMPNO, ENAME, SAL FROM EMP WHERE EMPNO = 7369;   -- toujours 800
GO
-- Augmentation => acceptée
UPDATE EMP SET SAL = 850 WHERE EMPNO = 7369;
GO
SELECT EMPNO, ENAME, SAL FROM EMP WHERE EMPNO = 7369;   -- 850
GO

/* =====================================================================
   2. Mise à jour automatique de DEPT.NBEMP
      - insertion   : +1 pour le département de l'employé
      - suppression : -1 pour le département de l'employé
      - modification du DEPTNO : -1 ancien département, +1 nouveau
      (traitement ensembliste : fonctionne aussi pour plusieurs lignes)
   ===================================================================== */
CREATE TRIGGER trg_NbEmp_Insert
ON EMP
AFTER INSERT
AS
BEGIN
    SET NOCOUNT ON;
    UPDATE D
    SET D.NBEMP = D.NBEMP + X.nb
    FROM DEPT D
    JOIN (SELECT DEPTNO, COUNT(*) AS nb FROM inserted GROUP BY DEPTNO) X
         ON X.DEPTNO = D.DEPTNO;
END
GO

CREATE TRIGGER trg_NbEmp_Delete
ON EMP
AFTER DELETE
AS
BEGIN
    SET NOCOUNT ON;
    UPDATE D
    SET D.NBEMP = D.NBEMP - X.nb
    FROM DEPT D
    JOIN (SELECT DEPTNO, COUNT(*) AS nb FROM deleted GROUP BY DEPTNO) X
         ON X.DEPTNO = D.DEPTNO;
END
GO

CREATE TRIGGER trg_NbEmp_Update
ON EMP
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF UPDATE(DEPTNO)
    BEGIN
        -- décrémenter l'ancien département
        UPDATE D
        SET D.NBEMP = D.NBEMP - X.nb
        FROM DEPT D
        JOIN (SELECT DEPTNO, COUNT(*) AS nb FROM deleted GROUP BY DEPTNO) X
             ON X.DEPTNO = D.DEPTNO;

        -- incrémenter le nouveau département
        UPDATE D
        SET D.NBEMP = D.NBEMP + X.nb
        FROM DEPT D
        JOIN (SELECT DEPTNO, COUNT(*) AS nb FROM inserted GROUP BY DEPTNO) X
             ON X.DEPTNO = D.DEPTNO;
    END
END
GO

/* =====================================================================
   3. Trigger : « le salaire d'un employé ne doit pas dépasser
      le salaire de son supérieur »
      On contrôle :
        - les employés insérés/modifiés par rapport à leur chef ;
        - les chefs modifiés par rapport à leurs subordonnés.
      NB : dans les données de l'énoncé, SCOTT et FORD (3000) gagnent déjà
      plus que JONES (2975). Le trigger ne contrôle que les nouvelles
      modifications, ces lignes existantes ne sont pas touchées.
   ===================================================================== */
CREATE TRIGGER trg_SalaireMaxChef
ON EMP
AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF UPDATE(SAL) OR UPDATE(MGR)
    BEGIN
        -- un employé ne gagne pas plus que son chef
        IF EXISTS (SELECT 1
                   FROM inserted i
                   JOIN EMP chef ON chef.EMPNO = i.MGR
                   WHERE i.SAL > chef.SAL)
        BEGIN
            RAISERROR ('Le salaire d''un employé ne doit pas dépasser celui de son supérieur.', 16, 1);
            ROLLBACK TRANSACTION;
            RETURN;
        END

        -- un chef ne gagne pas moins que ses subordonnés
        IF EXISTS (SELECT 1
                   FROM inserted i
                   JOIN deleted  d   ON d.EMPNO = i.EMPNO AND d.SAL <> i.SAL
                   JOIN EMP      sub ON sub.MGR = i.EMPNO
                   WHERE sub.SAL > i.SAL)
        BEGIN
            RAISERROR ('Le salaire d''un supérieur ne peut pas être inférieur à celui de ses subordonnés.', 16, 1);
            ROLLBACK TRANSACTION;
            RETURN;
        END
    END
END
GO

-- Test : ALLEN (chef BLAKE = 2850) passe à 3000 => refusé
UPDATE EMP SET SAL = 3000 WHERE EMPNO = 7499;
GO
-- Test : ALLEN passe à 2000 => accepté
UPDATE EMP SET SAL = 2000 WHERE EMPNO = 7499;
GO
-- Test : insertion d'un employé payé plus que son chef CLARK (2450) => refusé
INSERT INTO EMP VALUES (7934, 'MILLER', 'CLERK', 7782, '1982-01-23', 5000, NULL, 10);
GO
SELECT EMPNO, ENAME, MGR, SAL FROM EMP ORDER BY EMPNO;
GO

/* =====================================================================
   4. Forcer le nom de l'employé : première lettre en majuscule,
      le reste en minuscule (ex : 'dUPONT' -> 'Dupont')
      Le trigger corrige automatiquement le nom après insertion
      ou modification.
   ===================================================================== */
CREATE TRIGGER trg_FormatNom
ON EMP
AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF UPDATE(ENAME)
    BEGIN
        UPDATE E
        SET E.ENAME = UPPER(LEFT(E.ENAME, 1)) + LOWER(SUBSTRING(E.ENAME, 2, LEN(E.ENAME)))
        FROM EMP E
        JOIN inserted i ON i.EMPNO = E.EMPNO
        -- comparaison binaire (sensible à la casse) : on ne modifie
        -- que les noms mal écrits
        WHERE E.ENAME COLLATE Latin1_General_BIN
              <> (UPPER(LEFT(E.ENAME, 1)) + LOWER(SUBSTRING(E.ENAME, 2, LEN(E.ENAME))))
                 COLLATE Latin1_General_BIN;
    END
END
GO

/* Variante (si l'on préfère REFUSER au lieu de corriger) :
CREATE TRIGGER trg_FormatNom_Refus ON EMP AFTER INSERT, UPDATE AS
BEGIN
    IF EXISTS (SELECT 1 FROM inserted
               WHERE ENAME COLLATE Latin1_General_BIN
                     <> (UPPER(LEFT(ENAME,1)) + LOWER(SUBSTRING(ENAME,2,LEN(ENAME))))
                        COLLATE Latin1_General_BIN)
    BEGIN
        RAISERROR ('Le nom doit commencer par une majuscule suivie de minuscules.', 16, 1);
        ROLLBACK TRANSACTION;
    END
END
*/

/* =====================================================================
   Tests globaux (questions 2 et 4)
   ===================================================================== */
-- Insertion : nom 'jAMES' corrigé en 'James', NBEMP du dept 30 : 5 -> 6
INSERT INTO EMP VALUES (7900, 'jAMES', 'CLERK', 7698, '1981-12-03', 950, NULL, 30);
GO
SELECT EMPNO, ENAME, DEPTNO FROM EMP WHERE EMPNO = 7900;
SELECT * FROM DEPT;
GO

-- Modification du nom : 'mARTIN' -> 'Martin'
UPDATE EMP SET ENAME = 'mARTIN' WHERE EMPNO = 7654;
GO
SELECT EMPNO, ENAME FROM EMP WHERE EMPNO = 7654;     -- Martin
GO

-- Mutation : ADAMS passe du dept 20 au dept 40 => 20 : 5 -> 4, 40 : 0 -> 1
UPDATE EMP SET DEPTNO = 40 WHERE EMPNO = 7876;
GO
SELECT * FROM DEPT;
GO

-- Suppression : James quitte l'entreprise => dept 30 : 6 -> 5
DELETE FROM EMP WHERE EMPNO = 7900;
GO
SELECT * FROM DEPT;
GO

-- Liste des triggers créés sur EMP
SELECT name AS trigger_name, is_disabled
FROM sys.triggers
WHERE parent_id = OBJECT_ID('EMP');
GO
