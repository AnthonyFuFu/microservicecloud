CREATE DATABASE IF NOT EXISTS microservice_db DEFAULT CHARACTER SET utf8;

USE microservice_db;

CREATE TABLE member (
    member_id   BIGINT AUTO_INCREMENT PRIMARY KEY,
    member_name VARCHAR(100) NOT NULL,
    email       VARCHAR(200),
    db_source   VARCHAR(50)
) ENGINE=InnoDB DEFAULT CHARSET=utf8;

INSERT INTO member (member_name, email, db_source) VALUES ('Anthony', 'anthony@example.com', 'microservice_db');
INSERT INTO member (member_name, email, db_source) VALUES ('Alice', 'alice@example.com', 'microservice_db');
INSERT INTO member (member_name, email, db_source) VALUES ('Bob', 'bob@example.com', 'microservice_db');