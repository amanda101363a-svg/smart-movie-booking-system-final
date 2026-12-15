-- 建立專題用的資料庫
CREATE DATABASE MovieBookingSystem;
GO
USE MovieBookingSystem;
GO

-- 1. 電影主表
CREATE TABLE Movies (
    MovieID INT IDENTITY(1,1) PRIMARY KEY,
    Title NVARCHAR(255) NOT NULL,           -- NVARCHAR 支援中文字元
    Duration INT NOT NULL,                  -- 片長(分鐘)
    Rating NVARCHAR(50) NOT NULL,           -- 分級(普/護/輔/限)
    ReleaseDate DATE NOT NULL,              -- 上映日
    Score DECIMAL(2, 1) DEFAULT 0.0,        -- 評分(0.0 到 9.9)
    Summary NVARCHAR(MAX)                   -- 簡介
);

-- 2. 分類主表
CREATE TABLE Genres (
    GenreID INT IDENTITY(1,1) PRIMARY KEY,
    GenreName NVARCHAR(50) NOT NULL UNIQUE  -- 分類名稱(如：動作、科幻)
);

-- 3. 電影院表 (影城)
CREATE TABLE Cinemas (
    CinemaID INT IDENTITY(1,1) PRIMARY KEY,
    Name NVARCHAR(100) NOT NULL,
    Address NVARCHAR(255) NOT NULL
);

-- 4. 會員表
CREATE TABLE Members (
    MemberID INT IDENTITY(1,1) PRIMARY KEY,
    Name NVARCHAR(100) NOT NULL,
    Email VARCHAR(150) NOT NULL UNIQUE,
    Password VARCHAR(255) NOT NULL,  -- 示範用密碼欄位
    Phone VARCHAR(20),
    Role VARCHAR(20) NOT NULL DEFAULT 'user',

    CONSTRAINT CK_Members_Role
        CHECK (Role IN ('user', 'admin'))
);

--=================================================================
-- 階段二：建立第一層相依表 (依賴上述主表之強關聯表)
-- =================================================================

-- 5. 電影與分類對照表 (處理電影與分類的多對多關係)
CREATE TABLE Movie_Genre_Map (
    MovieID INT NOT NULL,
    GenreID INT NOT NULL,
    PRIMARY KEY (MovieID, GenreID),
    FOREIGN KEY (MovieID) REFERENCES Movies(MovieID) ON DELETE CASCADE,
    FOREIGN KEY (GenreID) REFERENCES Genres(GenreID) ON DELETE CASCADE
);

-- 6. 影廳表 (必須依賴電影院編號)
CREATE TABLE Auditoriums (
    AuditoriumID INT IDENTITY(1,1) PRIMARY KEY,
    CinemaID INT NOT NULL,
    Name NVARCHAR(50) NOT NULL,             -- 如：1號廳、IMAX廳
    FOREIGN KEY (CinemaID) REFERENCES Cinemas(CinemaID) ON DELETE CASCADE
);

-- =================================================================
-- 階段三：建立第二層相依表 (依賴影廳之衍生表)
-- =================================================================

-- 7. 座位表 (實體椅子，必須依賴影廳編號)
CREATE TABLE Seats (
    SeatID INT IDENTITY(1,1) PRIMARY KEY,
    AuditoriumID INT NOT NULL,
    SeatRow NVARCHAR(10) NOT NULL,          -- 排數(如：A排)
    SeatNo INT NOT NULL,                    -- 號碼(如：5號)
    FOREIGN KEY (AuditoriumID) REFERENCES Auditoriums(AuditoriumID) ON DELETE CASCADE
);

-- 8. 場次表 (時刻表，同時依賴電影與影廳)
CREATE TABLE Sessions (
    SessionID INT IDENTITY(1,1) PRIMARY KEY,
    MovieID INT NOT NULL,
    AuditoriumID INT NOT NULL,
    StartTime DATETIME NOT NULL,            -- 放映時間
    Price DECIMAL(10, 2) NOT NULL,          -- 該場次基礎票價
    FOREIGN KEY (MovieID) REFERENCES Movies(MovieID) ON DELETE CASCADE,
    FOREIGN KEY (AuditoriumID) REFERENCES Auditoriums(AuditoriumID) ON DELETE CASCADE
);

-- =================================================================
-- 階段四：建立交易與明細表 (購票核心，最後建立)
-- =================================================================

-- -- 9. 訂單主表 (拿掉 MemberID 的 CASCADE，保護歷史交易不隨會員銷戶而消失)
CREATE TABLE Orders (
    OrderID INT IDENTITY(1,1) PRIMARY KEY,
    MemberID INT NOT NULL,
    OrderDate DATETIME NOT NULL,
    TotalPrice DECIMAL(10, 2) NOT NULL,
    Status TINYINT DEFAULT 0,               -- 0:已付款, 1:已退款, 2:超時未付款
    FOREIGN KEY (MemberID) REFERENCES Members(MemberID)
);

-- 10. 訂單明細/票券表 (保留與 Orders 的 CASCADE，用來實現超時自動釋放座位)
CREATE TABLE Tickets (
    TicketID VARCHAR(50) PRIMARY KEY,       -- 組合式票券編號
    OrderID INT NOT NULL,
    SessionID INT NOT NULL,
    SeatID INT NOT NULL,
    TicketType NVARCHAR(20) NOT NULL,       -- 支援中文字
    ActualPrice DECIMAL(10, 2) NOT NULL,
    
    -- 保留 CASCADE：當後台 DELETE 掉「未付款超時訂單」時，明細才會跟著消失、自動解鎖座位
    FOREIGN KEY (OrderID) REFERENCES Orders(OrderID) ON DELETE CASCADE,
    FOREIGN KEY (SessionID) REFERENCES Sessions(SessionID),
    FOREIGN KEY (SeatID) REFERENCES Seats(SeatID),
    
    -- 安全防撞牆 (同場次同座位不重複)
    UNIQUE (SessionID, SeatID)
);
GO
