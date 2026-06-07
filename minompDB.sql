-- ==========================================
-- MINOMP DATABASE CREATION SCRIPT
-- Database Engine: MySQL 8.0
-- Target Database: minomp_db
-- ==========================================

SET FOREIGN_KEY_CHECKS = 0;

-- Drop database if exists and recreate
DROP DATABASE IF EXISTS minomp_db;
CREATE DATABASE minomp_db CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
USE minomp_db;

-- --------------------------------------------------
-- Table: languages
-- --------------------------------------------------
CREATE TABLE languages (
    id INT AUTO_INCREMENT PRIMARY KEY,
    language VARCHAR(100) NOT NULL,
    is_active TINYINT(1) DEFAULT 1 NOT NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP
) ENGINE=InnoDB;

-- --------------------------------------------------
-- Table: country_codes
-- --------------------------------------------------
CREATE TABLE country_codes (
    id INT AUTO_INCREMENT PRIMARY KEY,
    country_name VARCHAR(255) NOT NULL,
    country_code VARCHAR(50) NOT NULL,
    is_active TINYINT(1) DEFAULT 1 NOT NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP
) ENGINE=InnoDB;

-- --------------------------------------------------
-- Table: users
-- --------------------------------------------------
CREATE TABLE users (
    id INT AUTO_INCREMENT PRIMARY KEY,
    username VARCHAR(255) NOT NULL,
    email VARCHAR(255) NULL,
    password VARCHAR(255) NOT NULL,
    role VARCHAR(50) NOT NULL,
    referral_code VARCHAR(50) NULL,
    country_code_id INT NULL,
    mobileno VARCHAR(20) NULL,
    is_deleted TINYINT(1) DEFAULT 0 NOT NULL,
    token TEXT NULL,
    language_id INT NULL,
    refresh_token TEXT NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    deleted_at TIMESTAMP NULL,
    CONSTRAINT uq_user_email UNIQUE (email),
    CONSTRAINT uq_user_mobileno UNIQUE (mobileno),
    FOREIGN KEY (country_code_id) REFERENCES country_codes(id) ON DELETE SET NULL,
    FOREIGN KEY (language_id) REFERENCES languages(id) ON DELETE SET NULL
) ENGINE=InnoDB;

-- --------------------------------------------------
-- Table: rewards
-- --------------------------------------------------
CREATE TABLE rewards (
    id INT AUTO_INCREMENT PRIMARY KEY,
    reward_name VARCHAR(255) NOT NULL,
    reward_icon VARCHAR(255) NOT NULL,
    is_active TINYINT(1) DEFAULT 1 NOT NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP
) ENGINE=InnoDB;

-- --------------------------------------------------
-- Table: custome_rewards
-- --------------------------------------------------
CREATE TABLE custome_rewards (
    id INT AUTO_INCREMENT PRIMARY KEY,
    reward_name VARCHAR(255) NOT NULL,
    reward_icon VARCHAR(255) NOT NULL,
    userid INT NOT NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    FOREIGN KEY (userid) REFERENCES users(id) ON DELETE CASCADE
) ENGINE=InnoDB;

-- --------------------------------------------------
-- Table: connections
-- --------------------------------------------------
CREATE TABLE connections (
    id INT AUTO_INCREMENT PRIMARY KEY,
    parent_id INT NOT NULL,
    kid_id INT NOT NULL,
    status TINYINT(1) DEFAULT 1 NOT NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    FOREIGN KEY (parent_id) REFERENCES users(id) ON DELETE CASCADE,
    FOREIGN KEY (kid_id) REFERENCES users(id) ON DELETE CASCADE,
    CONSTRAINT uq_parent_kid UNIQUE (parent_id, kid_id)
) ENGINE=InnoDB;

-- --------------------------------------------------
-- Table: devices
-- --------------------------------------------------
CREATE TABLE devices (
    id INT AUTO_INCREMENT PRIMARY KEY,
    user_id INT NOT NULL,
    device_model VARCHAR(255) NULL,
    device_type VARCHAR(50) NULL,
    AppVersion VARCHAR(50) NULL,
    OsVersion VARCHAR(50) NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE
) ENGINE=InnoDB;

-- --------------------------------------------------
-- Table: proposals
-- --------------------------------------------------
CREATE TABLE proposals (
    id INT AUTO_INCREMENT PRIMARY KEY,
    user_id INT NOT NULL,
    proposal_name VARCHAR(255) NOT NULL,
    reward_id INT NULL,
    minomp_time INT NOT NULL,
    break_time INT NOT NULL,
    status VARCHAR(50) DEFAULT 'pending' NOT NULL,
    is_deleted TINYINT(1) DEFAULT 0 NOT NULL,
    is_received_reward TINYINT(1) DEFAULT 0 NOT NULL,
    start_datetime DATETIME NOT NULL,
    end_datetime DATETIME NOT NULL,
    reward_type VARCHAR(50) DEFAULT 'admin' NOT NULL,
    created_date TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_date TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE
) ENGINE=InnoDB;

-- --------------------------------------------------
-- Table: proposal_mapping
-- --------------------------------------------------
CREATE TABLE proposal_mapping (
    id INT AUTO_INCREMENT PRIMARY KEY,
    kid_id INT NOT NULL,
    parent_id INT NOT NULL,
    proposal_id INT NOT NULL,
    status VARCHAR(50) DEFAULT 'pending' NOT NULL,
    request_datetime DATETIME NOT NULL,
    updated_datetime DATETIME DEFAULT NULL ON UPDATE CURRENT_TIMESTAMP,
    FOREIGN KEY (kid_id) REFERENCES users(id) ON DELETE CASCADE,
    FOREIGN KEY (parent_id) REFERENCES users(id) ON DELETE CASCADE,
    FOREIGN KEY (proposal_id) REFERENCES proposals(id) ON DELETE CASCADE
) ENGINE=InnoDB;

-- --------------------------------------------------
-- Table: time_tracking
-- --------------------------------------------------
CREATE TABLE time_tracking (
    id INT AUTO_INCREMENT PRIMARY KEY,
    proposal_id INT NOT NULL,
    start_time DATETIME NOT NULL,
    end_time DATETIME NOT NULL,
    break_time_used INT DEFAULT 0,
    spent_time INT DEFAULT 0,
    used_breaktime INT DEFAULT 0,
    create_date TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_date TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    FOREIGN KEY (proposal_id) REFERENCES proposals(id) ON DELETE CASCADE
) ENGINE=InnoDB;

-- --------------------------------------------------
-- Table: otp
-- --------------------------------------------------
CREATE TABLE otp (
    id INT AUTO_INCREMENT PRIMARY KEY,
    code VARCHAR(10) NOT NULL,
    userid INT NOT NULL,
    expiredatetime DATETIME NOT NULL,
    create_datetime DATETIME NOT NULL,
    is_used TINYINT(1) DEFAULT 0 NOT NULL,
    count INT DEFAULT 0 NOT NULL,
    is_expired TINYINT(1) DEFAULT 0 NOT NULL,
    otpType VARCHAR(50) NULL,
    FOREIGN KEY (userid) REFERENCES users(id) ON DELETE CASCADE
) ENGINE=InnoDB;

-- --------------------------------------------------
-- Table: user_photos
-- --------------------------------------------------
CREATE TABLE user_photos (
    id INT AUTO_INCREMENT PRIMARY KEY,
    user_id INT NOT NULL,
    photo LONGBLOB NOT NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE
) ENGINE=InnoDB;

-- --------------------------------------------------
-- Table: todos
-- --------------------------------------------------
CREATE TABLE todos (
    id INT AUTO_INCREMENT PRIMARY KEY,
    title VARCHAR(255) NOT NULL,
    description TEXT NULL,
    completed TINYINT(1) DEFAULT 0 NOT NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
) ENGINE=InnoDB;

-- --------------------------------------------------
-- Table: logs
-- --------------------------------------------------
CREATE TABLE logs (
    id INT AUTO_INCREMENT PRIMARY KEY,
    request_path VARCHAR(255) NOT NULL,
    request_method VARCHAR(50) NOT NULL,
    request_data TEXT NULL,
    log_message TEXT NULL,
    log_messagetype VARCHAR(50) NOT NULL,
    response_data TEXT NULL,
    request_datetime DATETIME NOT NULL,
    response_datetime DATETIME NOT NULL,
    user_id INT NULL,
    FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE SET NULL
) ENGINE=InnoDB;

-- --------------------------------------------------
-- Table: points
-- --------------------------------------------------
CREATE TABLE points (
    id INT AUTO_INCREMENT PRIMARY KEY,
    user_id INT NOT NULL,
    points_earned INT DEFAULT 0 NOT NULL,
    referral_code_id INT NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE
) ENGINE=InnoDB;

-- --------------------------------------------------
-- Table: sessions
-- --------------------------------------------------
CREATE TABLE sessions (
    id INT AUTO_INCREMENT PRIMARY KEY,
    user_id INT NOT NULL,
    session_id VARCHAR(255) NULL,
    device_id INT NULL,
    latitude DECIMAL(9,6) NULL,
    longitude DECIMAL(9,6) NULL,
    login_datetime DATETIME NULL,
    logout_datetime DATETIME NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE,
    FOREIGN KEY (device_id) REFERENCES devices(id) ON DELETE SET NULL
) ENGINE=InnoDB;

-- --------------------------------------------------
-- Table: referrals
-- --------------------------------------------------
CREATE TABLE referrals (
    id INT AUTO_INCREMENT PRIMARY KEY,
    referred_by_id INT NOT NULL,
    referred_to_id INT NOT NULL,
    referral_code VARCHAR(50) NULL,
    is_active TINYINT(1) DEFAULT 1 NOT NULL,
    create_date DATETIME DEFAULT CURRENT_TIMESTAMP,
    updated_date DATETIME DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    FOREIGN KEY (referred_by_id) REFERENCES users(id) ON DELETE CASCADE,
    FOREIGN KEY (referred_to_id) REFERENCES users(id) ON DELETE CASCADE
) ENGINE=InnoDB;

-- --------------------------------------------------
-- Table: notificationtype
-- --------------------------------------------------
CREATE TABLE notificationtype (
    ID INT AUTO_INCREMENT PRIMARY KEY,
    Name VARCHAR(255) NOT NULL,
    CreatedBy INT NULL,
    CreatedDate DATETIME DEFAULT CURRENT_TIMESTAMP,
    UpdatedBy INT NULL,
    UpdatedDate DATETIME DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    Status VARCHAR(50) DEFAULT '1' NOT NULL,
    FOREIGN KEY (CreatedBy) REFERENCES users(id) ON DELETE SET NULL,
    FOREIGN KEY (UpdatedBy) REFERENCES users(id) ON DELETE SET NULL
) ENGINE=InnoDB;

-- --------------------------------------------------
-- Table: notification
-- --------------------------------------------------
CREATE TABLE notification (
    id INT AUTO_INCREMENT PRIMARY KEY,
    notification_typeid INT NOT NULL,
    senderid INT NULL,
    receiverid INT NOT NULL,
    notification_data TEXT NULL,
    created_date DATETIME DEFAULT CURRENT_TIMESTAMP,
    expired_date DATETIME NULL,
    updated_date DATETIME DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    is_read TINYINT(1) DEFAULT 0 NOT NULL,
    is_deleted TINYINT(1) DEFAULT 0 NOT NULL,
    FOREIGN KEY (notification_typeid) REFERENCES notificationtype(ID) ON DELETE CASCADE,
    FOREIGN KEY (senderid) REFERENCES users(id) ON DELETE SET NULL,
    FOREIGN KEY (receiverid) REFERENCES users(id) ON DELETE CASCADE
) ENGINE=InnoDB;

-- ==========================================
-- INDEX STATEMENTS FOR PERFORMANCE OPTIMIZATION
-- ==========================================

-- Users
CREATE INDEX idx_users_role ON users(role);
CREATE INDEX idx_users_is_deleted ON users(is_deleted);
CREATE INDEX idx_users_email_deleted ON users(email, is_deleted);
CREATE INDEX idx_users_mobileno_deleted ON users(mobileno, is_deleted);

-- Proposals
CREATE INDEX idx_proposals_userid_deleted_status ON proposals(user_id, is_deleted, status);
CREATE INDEX idx_proposals_dates ON proposals(start_datetime, end_datetime);

-- Proposal Mapping
CREATE INDEX idx_proposal_mapping_kid ON proposal_mapping(kid_id);
CREATE INDEX idx_proposal_mapping_parent ON proposal_mapping(parent_id);
CREATE INDEX idx_proposal_mapping_proposal ON proposal_mapping(proposal_id);
CREATE INDEX idx_proposal_mapping_status ON proposal_mapping(status);

-- Time Tracking
CREATE INDEX idx_time_tracking_proposal ON time_tracking(proposal_id);
CREATE INDEX idx_time_tracking_end_time ON time_tracking(end_time DESC);

-- OTP
CREATE INDEX idx_otp_userid_code_status ON otp(userid, code, is_used, is_expired, expiredatetime);

-- User Photos
CREATE INDEX idx_user_photos_userid ON user_photos(user_id);
CREATE INDEX idx_user_photos_created_at ON user_photos(created_at DESC);

-- Todos
CREATE INDEX idx_todos_created_at ON todos(created_at DESC);

-- Logs
CREATE INDEX idx_logs_userid ON logs(user_id);
CREATE INDEX idx_logs_request_datetime ON logs(request_datetime DESC);

-- Devices
CREATE INDEX idx_devices_userid ON devices(user_id);

-- Custom Rewards
CREATE INDEX idx_custom_rewards_userid ON custome_rewards(userid);

-- Sessions
CREATE INDEX idx_sessions_userid ON sessions(user_id);
CREATE INDEX idx_sessions_deviceid ON sessions(device_id);

-- Referrals
CREATE INDEX idx_referrals_by_id ON referrals(referred_by_id);
CREATE INDEX idx_referrals_to_id ON referrals(referred_to_id);

-- Notifications
CREATE INDEX idx_notification_receiver_read ON notification(receiverid, is_read);
CREATE INDEX idx_notification_type ON notification(notification_typeid);

-- ==========================================
-- MASTER / SEED DATA
-- ==========================================

-- Seed standard languages
INSERT INTO languages (language, is_active) VALUES
('English', 1),
('Spanish', 1),
('French', 1);

-- Seed standard country codes
INSERT INTO country_codes (country_name, country_code, is_active) VALUES
('United States', '+1', 1),
('India', '+91', 1),
('United Kingdom', '+44', 1),
('Canada', '+1', 1),
('Australia', '+61', 1);

-- Seed standard admin rewards
INSERT INTO rewards (reward_name, reward_icon, is_active) VALUES
('1 Hour Screen Time', 'screen_time.png', 1),
('Ice Cream Treat', 'ice_cream.png', 1),
('Playdate with Friends', 'playdate.png', 1),
('New Toy', 'toy.png', 1),
('Extra Pocket Money', 'pocket_money.png', 1);

-- Seed standard notification types
INSERT INTO notificationtype (Name, Status) VALUES
('Proposal Created', '1'),
('Proposal Updated', '1'),
('Proposal Status Changed', '1'),
('Time Tracking Alert', '1');

SET FOREIGN_KEY_CHECKS = 1;
