-- ==========================================================
-- BASE DE DONNEES : GESTION VENTE FRUITS
-- VERSION PROFESSIONNELLE COMPLETE
-- ==========================================================

DROP DATABASE IF EXISTS gestion_vente_fruits;
CREATE DATABASE gestion_vente_fruits;

\c gestion_vente_fruits;

CREATE SCHEMA vente;
SET search_path TO vente;

-- ==========================================================
-- TABLES
-- ==========================================================

CREATE TABLE categorie_fruit (
    id_categorie SERIAL PRIMARY KEY,
    nom VARCHAR(100) UNIQUE NOT NULL,
    description TEXT,
    date_creation TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE fruit (
    id_fruit SERIAL PRIMARY KEY,
    nom VARCHAR(100) NOT NULL,
    id_categorie INT REFERENCES categorie_fruit(id_categorie),
    origine VARCHAR(100),
    prix_achat NUMERIC(10,2) CHECK(prix_achat > 0),
    prix_vente NUMERIC(10,2) CHECK(prix_vente > 0),
    unite VARCHAR(20) DEFAULT 'kg',
    seuil_alerte INT DEFAULT 5,
    actif BOOLEAN DEFAULT TRUE,
    date_creation TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE fournisseur (
    id_fournisseur SERIAL PRIMARY KEY,
    nom VARCHAR(150) NOT NULL,
    telephone VARCHAR(20),
    email VARCHAR(150),
    adresse TEXT,
    ville VARCHAR(100),
    pays VARCHAR(100),
    date_creation TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE stock (
    id_stock SERIAL PRIMARY KEY,
    id_fruit INT UNIQUE REFERENCES fruit(id_fruit),
    quantite_disponible INT DEFAULT 0,
    date_mise_a_jour TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE approvisionnement (
    id_approvisionnement SERIAL PRIMARY KEY,
    id_fruit INT REFERENCES fruit(id_fruit),
    id_fournisseur INT REFERENCES fournisseur(id_fournisseur),
    quantite INT CHECK(quantite > 0),
    prix_unitaire NUMERIC(10,2),
    date_approvisionnement TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE client (
    id_client SERIAL PRIMARY KEY,
    nom VARCHAR(150),
    telephone VARCHAR(20),
    email VARCHAR(150),
    adresse TEXT,
    type_client VARCHAR(30)
    CHECK(type_client IN ('DETAIL','GROSSISTE')),
    date_creation TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE vente (
    id_vente SERIAL PRIMARY KEY,
    id_client INT REFERENCES client(id_client),
    date_vente TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    total NUMERIC(12,2) DEFAULT 0,
    mode_paiement VARCHAR(30)
    CHECK(mode_paiement IN ('CASH','MOBILE_MONEY','CARTE')),
    statut VARCHAR(20)
    CHECK(statut IN ('PAYE','EN_ATTENTE','ANNULE'))
);

CREATE TABLE detail_vente (
    id_detail SERIAL PRIMARY KEY,
    id_vente INT REFERENCES vente(id_vente) ON DELETE CASCADE,
    id_fruit INT REFERENCES fruit(id_fruit),
    quantite INT CHECK(quantite > 0),
    prix_unitaire NUMERIC(10,2),
    sous_total NUMERIC(12,2) GENERATED ALWAYS AS (quantite * prix_unitaire) STORED
);

CREATE TABLE paiement (
    id_paiement SERIAL PRIMARY KEY,
    id_vente INT REFERENCES vente(id_vente),
    montant NUMERIC(12,2),
    mode_paiement VARCHAR(30),
    reference_transaction VARCHAR(100),
    date_paiement TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE perte_fruit (
    id_perte SERIAL PRIMARY KEY,
    id_fruit INT REFERENCES fruit(id_fruit),
    quantite INT,
    raison TEXT,
    date_perte TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE utilisateur (
    id_utilisateur SERIAL PRIMARY KEY,
    nom VARCHAR(100),
    username VARCHAR(50) UNIQUE,
    mot_de_passe_hash TEXT NOT NULL,
    role VARCHAR(30)
    CHECK(role IN ('ADMIN','CAISSIER')),
    actif BOOLEAN DEFAULT TRUE,
    date_creation TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- ==========================================================
-- INDEX
-- ==========================================================

CREATE INDEX idx_fruit_cat ON fruit(id_categorie);
CREATE INDEX idx_stock_fruit ON stock(id_fruit);
CREATE INDEX idx_vente_client ON vente(id_client);

-- ==========================================================
-- TRIGGER STOCK ENTREE
-- ==========================================================

CREATE OR REPLACE FUNCTION maj_stock_entree()
RETURNS TRIGGER AS $$
BEGIN
    INSERT INTO stock(id_fruit, quantite_disponible)
    VALUES (NEW.id_fruit, NEW.quantite)
    ON CONFLICT (id_fruit)
    DO UPDATE SET
        quantite_disponible = stock.quantite_disponible + NEW.quantite,
        date_mise_a_jour = CURRENT_TIMESTAMP;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_stock_entree
AFTER INSERT ON approvisionnement
FOR EACH ROW
EXECUTE FUNCTION maj_stock_entree();

-- ==========================================================
-- TRIGGER STOCK SORTIE
-- ==========================================================

CREATE OR REPLACE FUNCTION maj_stock_sortie()
RETURNS TRIGGER AS $$
BEGIN
    UPDATE stock
    SET quantite_disponible = quantite_disponible - NEW.quantite,
        date_mise_a_jour = CURRENT_TIMESTAMP
    WHERE id_fruit = NEW.id_fruit;

    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_stock_sortie
AFTER INSERT ON detail_vente
FOR EACH ROW
EXECUTE FUNCTION maj_stock_sortie();

-- ==========================================================
-- TRIGGER CALCUL TOTAL VENTE
-- ==========================================================

CREATE OR REPLACE FUNCTION calcul_total_vente()
RETURNS TRIGGER AS $$
BEGIN
    UPDATE vente
    SET total = (
        SELECT COALESCE(SUM(sous_total),0)
        FROM detail_vente
        WHERE id_vente = NEW.id_vente
    )
    WHERE id_vente = NEW.id_vente;

    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_total_vente
AFTER INSERT ON detail_vente
FOR EACH ROW
EXECUTE FUNCTION calcul_total_vente();

-- ==========================================================
-- DONNEES TEST
-- ==========================================================

INSERT INTO categorie_fruit(nom, description) VALUES
('Agrumes','Fruits riches en vitamine C'),
('Tropicaux','Fruits exotiques'),
('Baies','Petits fruits');

INSERT INTO fruit(nom,id_categorie,origine,prix_achat,prix_vente,seuil_alerte)
VALUES
('Orange',1,'RDC',1.20,2.00,10),
('Mangue',2,'RDC',2.00,3.50,8),
('Fraise',3,'Rwanda',3.00,5.00,5);

INSERT INTO fournisseur(nom,telephone,ville,pays)
VALUES
('Fruits Kivu','099999999','Goma','RDC'),
('Agro Rwanda','088888888','Kigali','Rwanda');

INSERT INTO client(nom,telephone,type_client)
VALUES
('Jean Muteba','097777777','DETAIL'),
('Marché Virunga','096666666','GROSSISTE');

INSERT INTO utilisateur(nom,username,mot_de_passe_hash,role)
VALUES
('Admin Principal','admin','$2b$12$hashdemo','ADMIN');

-- ==========================================================
-- APPROVISIONNEMENT
-- ==========================================================

INSERT INTO approvisionnement(id_fruit,id_fournisseur,quantite,prix_unitaire)
VALUES
(1,1,100,1.20),
(2,1,80,2.00),
(3,2,50,3.00);

-- ==========================================================
-- VENTES
-- ==========================================================

INSERT INTO vente(id_client,mode_paiement,statut)
VALUES (1,'MOBILE_MONEY','PAYE');

INSERT INTO detail_vente(id_vente,id_fruit,quantite,prix_unitaire)
VALUES
(1,1,5,2.00),
(1,2,3,3.50);

-- ==========================================================
-- PAIEMENT
-- ==========================================================

INSERT INTO paiement(id_vente,montant,mode_paiement,reference_transaction)
VALUES
(1,20.50,'MOBILE_MONEY','MPESA001');

-- ==========================================================
-- PERTES
-- ==========================================================

INSERT INTO perte_fruit(id_fruit,quantite,raison)
VALUES
(3,2,'Produit abimé');

-- ==========================================================
-- VUES ANALYTIQUES
-- ==========================================================

CREATE VIEW vue_stock_alerte AS
SELECT
    f.nom,
    s.quantite_disponible,
    f.seuil_alerte
FROM stock s
JOIN fruit f ON s.id_fruit = f.id_fruit
WHERE s.quantite_disponible <= f.seuil_alerte;

CREATE VIEW vue_top_ventes AS
SELECT
    f.nom,
    SUM(d.quantite) AS total_vendu
FROM detail_vente d
JOIN fruit f ON d.id_fruit = f.id_fruit
GROUP BY f.nom
ORDER BY total_vendu DESC;

CREATE VIEW vue_chiffre_affaires AS
SELECT
    SUM(total) AS chiffre_affaires_total
FROM vente
WHERE statut='PAYE';

-- ==========================================================
-- TESTS
-- ==========================================================

SELECT * FROM stock;
SELECT * FROM vue_stock_alerte;
SELECT * FROM vue_top_ventes;
SELECT * FROM vue_chiffre_affaires;