-- 一次建好整個資料庫（由 test.sql 和各 upgrade 檔合併而成）。在 SSMS 開啟後按 F5。
IF DB_ID('MovieBookingSystem_New') IS NOT NULL
BEGIN
    PRINT N'MovieBookingSystem_New 已經存在，沒有做任何變更。';
    SET NOEXEC ON;
END
GO
-- ===== test.sql =====
CREATE DATABASE MovieBookingSystem_New; 
GO

USE MovieBookingSystem_New;
GO

CREATE TABLE Member (
    MemberID INT IDENTITY(1,1) PRIMARY KEY,
    Name NVARCHAR(50) NOT NULL,
    Phone VARCHAR(20) NOT NULL,
    Email VARCHAR(100) NOT NULL,
    PasswordHash NVARCHAR(255) NOT NULL,
    Role VARCHAR(10) NOT NULL DEFAULT 'User',
    CreatedAt DATETIME2 NOT NULL DEFAULT SYSDATETIME(),

    CONSTRAINT UQ_Member_Email UNIQUE (Email),

    CONSTRAINT CK_Member_Role
    CHECK (Role IN ('User', 'Admin'))
);
GO

CREATE TABLE Movie (
    MovieID INT IDENTITY(1,1) PRIMARY KEY,
    Title NVARCHAR(100) NOT NULL,
    Rating NVARCHAR(20) NOT NULL,
    Description NVARCHAR(MAX),
    Duration INT NOT NULL,
    ReleaseDate DATE NOT NULL,
    PosterURL NVARCHAR(500),
    IsPublished BIT NOT NULL DEFAULT 0,
    CreatedAt DATETIME2 NOT NULL DEFAULT SYSDATETIME(),

    CONSTRAINT CK_Movie_Duration
    CHECK (Duration > 0),

    CONSTRAINT CK_Movie_Rating
    CHECK (Rating IN (
        N'普遍級',
        N'保護級',
        N'輔導十二歲級',
        N'輔導十五歲級',
        N'限制級'
    ))
);
GO

CREATE TABLE Genre (
    GenreID INT IDENTITY(1,1) PRIMARY KEY,
    GenreName NVARCHAR(30) NOT NULL,

    CONSTRAINT UQ_Genre_Name
    UNIQUE (GenreName)
);
GO

CREATE TABLE MovieGenre (
    MovieID INT NOT NULL,
    GenreID INT NOT NULL,

    CONSTRAINT PK_MovieGenre
    PRIMARY KEY (MovieID, GenreID),

    CONSTRAINT FK_MovieGenre_Movie
    FOREIGN KEY (MovieID)
    REFERENCES Movie(MovieID),

    CONSTRAINT FK_MovieGenre_Genre
    FOREIGN KEY (GenreID)
    REFERENCES Genre(GenreID)
);
GO

CREATE TABLE Cinema (
    CinemaID INT IDENTITY(1,1) PRIMARY KEY,
    CinemaName NVARCHAR(100) NOT NULL,
    Address NVARCHAR(255) NOT NULL,
    Phone VARCHAR(20),
    IsActive BIT NOT NULL DEFAULT 1
);
GO

CREATE TABLE Theater (
    TheaterID INT IDENTITY(1,1) PRIMARY KEY,
    CinemaID INT NOT NULL,
    TheaterName NVARCHAR(50) NOT NULL,

    CONSTRAINT FK_Theater_Cinema
    FOREIGN KEY (CinemaID)
    REFERENCES Cinema(CinemaID),

    CONSTRAINT UQ_Theater_Cinema_Name
    UNIQUE (CinemaID, TheaterName)
);
GO

CREATE TABLE Seat (
    SeatID INT IDENTITY(1,1) PRIMARY KEY,
    TheaterID INT NOT NULL,
    RowLabel NVARCHAR(5) NOT NULL,
    SeatNumber INT NOT NULL,

    CONSTRAINT FK_Seat_Theater
    FOREIGN KEY (TheaterID)
    REFERENCES Theater(TheaterID),

    CONSTRAINT UQ_Seat_Position
    UNIQUE (TheaterID, RowLabel, SeatNumber),

    CONSTRAINT CK_Seat_Number
    CHECK (SeatNumber > 0)
);
GO

CREATE TABLE MovieSession (
    SessionID INT IDENTITY(1,1) PRIMARY KEY,
    MovieID INT NOT NULL,
    TheaterID INT NOT NULL,
    StartTime DATETIME2 NOT NULL,
    TicketBasePrice DECIMAL(10,2) NOT NULL,
    IsActive BIT NOT NULL DEFAULT 1,
    CreatedAt DATETIME2 NOT NULL DEFAULT SYSDATETIME(),

    CONSTRAINT FK_Session_Movie
    FOREIGN KEY (MovieID)
    REFERENCES Movie(MovieID),

    CONSTRAINT FK_Session_Theater
    FOREIGN KEY (TheaterID)
    REFERENCES Theater(TheaterID),

    CONSTRAINT CK_Session_Price
    CHECK (TicketBasePrice >= 0),

    CONSTRAINT UQ_Theater_StartTime
    UNIQUE (TheaterID, StartTime)
);
GO

CREATE TABLE SessionSeat (
    SessionSeatID INT IDENTITY(1,1) NOT NULL,
    SessionID INT NOT NULL,
    SeatID INT NOT NULL,
    Status VARCHAR(15) NOT NULL DEFAULT 'Available',

    CONSTRAINT PK_SessionSeat
    PRIMARY KEY (SessionSeatID),

    CONSTRAINT UQ_SessionSeat_Seat
    UNIQUE (SessionID, SeatID),

    CONSTRAINT FK_SessionSeat_Session
    FOREIGN KEY (SessionID)
    REFERENCES MovieSession(SessionID),

    CONSTRAINT FK_SessionSeat_Seat
    FOREIGN KEY (SeatID)
    REFERENCES Seat(SeatID),

    CONSTRAINT CK_SessionSeat_Status
    CHECK (Status IN ('Available', 'Sold'))
);
GO

CREATE TABLE TicketType (
    TicketTypeID INT IDENTITY(1,1) PRIMARY KEY,
    TypeName NVARCHAR(30) NOT NULL,
    DiscountRate DECIMAL(4,2) NOT NULL,
    IsActive BIT NOT NULL DEFAULT 1,

    CONSTRAINT UQ_TicketType_Name
    UNIQUE (TypeName),

    CONSTRAINT CK_TicketType_Discount
    CHECK (DiscountRate > 0 AND DiscountRate <= 1)
);
GO

CREATE TABLE Booking (
    BookingID INT IDENTITY(1,1) PRIMARY KEY,
    MemberID INT NOT NULL,
    SessionID INT NOT NULL,
    BookingCode VARCHAR(30) NOT NULL,
    BookingDate DATETIME2 NOT NULL DEFAULT SYSDATETIME(),
    Status VARCHAR(20) NOT NULL DEFAULT 'Confirmed',
    TotalAmount DECIMAL(10,2) NOT NULL DEFAULT 0,

    CONSTRAINT FK_Booking_Member
    FOREIGN KEY (MemberID)
    REFERENCES Member(MemberID),

    CONSTRAINT FK_Booking_Session
    FOREIGN KEY (SessionID)
    REFERENCES MovieSession(SessionID),

    CONSTRAINT UQ_Booking_Code
    UNIQUE (BookingCode),

    CONSTRAINT CK_Booking_Status
    CHECK (Status IN (
        'Confirmed',
        'PartiallyCancelled',
        'Cancelled'
    )),

    CONSTRAINT CK_Booking_Amount
    CHECK (TotalAmount >= 0)
);
GO

CREATE TABLE BookingSeat (
    BookingSeatID INT IDENTITY(1,1) PRIMARY KEY,
    BookingID INT NOT NULL,
    SessionSeatID INT NOT NULL,
    TicketTypeID INT NOT NULL,
    TicketNumber VARCHAR(50) NOT NULL,
    Price DECIMAL(10,2) NOT NULL,
    TicketStatus VARCHAR(15) NOT NULL DEFAULT 'Active',

    CONSTRAINT FK_BookingSeat_Booking
    FOREIGN KEY (BookingID)
    REFERENCES Booking(BookingID),

    CONSTRAINT FK_BookingSeat_SessionSeat
    FOREIGN KEY (SessionSeatID)
    REFERENCES SessionSeat(SessionSeatID),

    CONSTRAINT FK_BookingSeat_TicketType
    FOREIGN KEY (TicketTypeID)
    REFERENCES TicketType(TicketTypeID),

    CONSTRAINT UQ_TicketNumber
    UNIQUE (TicketNumber),

    CONSTRAINT CK_BookingSeat_Price
    CHECK (Price >= 0),

    CONSTRAINT CK_BookingSeat_Status
    CHECK (TicketStatus IN ('Active', 'Cancelled'))
);
GO

CREATE UNIQUE INDEX UX_BookingSeat_ActiveSeat
ON BookingSeat(SessionSeatID)
WHERE TicketStatus = 'Active';
GO

CREATE TABLE AdminLog (
    LogID INT IDENTITY(1,1) PRIMARY KEY,
    AdminID INT NOT NULL,
    Action NVARCHAR(200) NOT NULL,
    CreatedAt DATETIME2 NOT NULL DEFAULT SYSDATETIME(),

    CONSTRAINT FK_AdminLog_Member
    FOREIGN KEY (AdminID)
    REFERENCES Member(MemberID)
);
GO

CREATE TABLE OrderStatusLog (
    LogID INT IDENTITY(1,1) PRIMARY KEY,
    BookingID INT NOT NULL,
    OperatorID INT NOT NULL,
    OldStatus VARCHAR(20) NOT NULL,
    NewStatus VARCHAR(20) NOT NULL,
    CreatedAt DATETIME2 NOT NULL DEFAULT SYSDATETIME(),

    CONSTRAINT FK_OrderStatusLog_Booking
    FOREIGN KEY (BookingID)
    REFERENCES Booking(BookingID),

    CONSTRAINT FK_OrderStatusLog_Member
    FOREIGN KEY (OperatorID)
    REFERENCES Member(MemberID)
);
GO
 

INSERT INTO Genre (GenreName)
VALUES
(N'動作'),
(N'奇幻'),
(N'科幻'),
(N'喜劇'),
(N'恐怖'),
(N'驚悚與懸疑'),
(N'動畫'),
(N'冒險'),
(N'劇情'),
(N'愛情');
GO

INSERT INTO TicketType (TypeName, DiscountRate)
VALUES
(N'全票', 1.00),
(N'學生票', 0.80),
(N'敬老票', 0.50);
GO

INSERT INTO Cinema (CinemaName, Address, Phone)
VALUES
(N'台北信義威秀', N'台北市信義區松壽路18號', '02-87805566'),
(N'板橋大遠百威秀', N'新北市板橋區新站路28號', '02-77380088');
GO

INSERT INTO Theater (CinemaID, TheaterName)
VALUES
(1, N'第1廳'),
(1, N'第2廳'),
(2, N'第1廳');
GO

-- 1. 自動替所有影廳 (信義第1廳、信義第2廳、板橋第1廳) 建滿 A~D 排、每排 1~8 號座位
INSERT INTO Seat (TheaterID, RowLabel, SeatNumber)
SELECT 
    t.TheaterID,
    CHAR(65 + r.RowNum),
    s.SeatNum
FROM Theater t
CROSS JOIN (VALUES (0),(1),(2),(3)) AS r(RowNum)
CROSS JOIN (VALUES (1),(2),(3),(4),(5),(6),(7),(8)) AS s(SeatNum);
GO

-- 2. 新增測試電影與類型關聯
INSERT INTO Movie (Title, Rating, Description, Duration, ReleaseDate, PosterURL, IsPublished)
VALUES (
    N'測試電影',
    N'普遍級',
    N'這是一部用來測試訂票系統的電影。',
    120,
    '2026-12-01',
    'https://example.com/poster.jpg',
    1
);
GO

INSERT INTO MovieGenre (MovieID, GenreID)
VALUES (1, 1), (1, 3), (1, 8);
GO

-- 3. 建立未來場次並動態抓取 SessionID 初始化座位 (不寫死 ID 1 或 2)
DECLARE @NewSessionID INT;

-- 場次 A：台北信義威秀 第1廳
INSERT INTO MovieSession (MovieID, TheaterID, StartTime, TicketBasePrice)
VALUES (1, 1, '2026-12-20T19:30:00', 300);

SET @NewSessionID = SCOPE_IDENTITY();

INSERT INTO SessionSeat (SessionID, SeatID, Status)
SELECT @NewSessionID, SeatID, 'Available'
FROM Seat
WHERE TheaterID = 1;

-- 場次 B：台北信義威秀 第2廳
INSERT INTO MovieSession (MovieID, TheaterID, StartTime, TicketBasePrice)
VALUES (1, 2, '2026-12-20T21:30:00', 300);

SET @NewSessionID = SCOPE_IDENTITY();

INSERT INTO SessionSeat (SessionID, SeatID, Status)
SELECT @NewSessionID, SeatID, 'Available'
FROM Seat
WHERE TheaterID = 2;
GO

-- 建立訂票用的表值型別
CREATE TYPE dbo.SeatIDList AS TABLE
(
    SeatID INT PRIMARY KEY
);
GO

USE [MovieBookingSystem_New]
GO
/****** 物件:  StoredProcedure [dbo].[usp_AddBookingSeats]    指令碼日期: 2026/12/4 上午 12:48:22 ******/
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE   PROCEDURE [dbo].[usp_AddBookingSeats]
    @BookingID INT,
    @MemberID INT,
    @SessionID INT,
    @TicketTypeID INT,
    @SeatIDs dbo.SeatIDList READONLY
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    BEGIN TRY
        BEGIN TRANSACTION;

        DECLARE @SeatCount INT;
        DECLARE @ExistingCount INT;
        DECLARE @DiscountRate DECIMAL(5,2);
        DECLARE @BasePrice DECIMAL(10,2);
        DECLARE @Price DECIMAL(10,2);

        -- 本次購買的座位數量
        SELECT @SeatCount = COUNT(*)
        FROM @SeatIDs;

        IF @SeatCount = 0
            THROW 50001, N'請至少選擇一個座位。', 1;

        -- 鎖定訂單，避免同一訂單同時新增多批票券
        IF NOT EXISTS (
            SELECT 1
            FROM Booking WITH (UPDLOCK, HOLDLOCK)
            WHERE BookingID = @BookingID
              AND MemberID = @MemberID
              AND SessionID = @SessionID
              AND Status = 'Confirmed'
        )
            THROW 50002, N'訂單不存在或目前無法購票。', 1;

        -- 計算目前有效票數
        SELECT @ExistingCount = COUNT(*)
        FROM BookingSeat
        WHERE BookingID = @BookingID
          AND TicketStatus = 'Active';

        -- 最多六張
        IF @ExistingCount + @SeatCount > 6
            THROW 50003, N'每筆訂單最多只能購買六張電影票。', 1;

        -- 取得票種折扣
        SELECT @DiscountRate = DiscountRate
        FROM TicketType
        WHERE TicketTypeID = @TicketTypeID
          AND IsActive = 1;

        IF @DiscountRate IS NULL
            THROW 50004, N'票種不存在或已停用。', 1;

        -- 取得場次票價
        SELECT @BasePrice = TicketBasePrice
        FROM MovieSession
        WHERE SessionID = @SessionID;

        IF @BasePrice IS NULL
            THROW 50005, N'找不到電影場次。', 1;

        SET @Price = ROUND(@BasePrice * @DiscountRate, 2);

        -- 確認所有座位都屬於該場次，且目前可購買
        IF EXISTS (
            SELECT 1
            FROM @SeatIDs x
            LEFT JOIN SessionSeat ss WITH (UPDLOCK, HOLDLOCK)
                ON ss.SessionID = @SessionID
               AND ss.SeatID = x.SeatID
            WHERE ss.SeatID IS NULL
               OR ss.Status <> 'Available'
        )
            THROW 50006, N'部分座位已售出或不存在，請重新選擇。', 1;

        -- 鎖定並更新座位
        UPDATE ss
        SET Status = 'Sold'
        FROM SessionSeat ss
        INNER JOIN @SeatIDs x
            ON x.SeatID = ss.SeatID
        WHERE ss.SessionID = @SessionID
          AND ss.Status = 'Available';

        IF @@ROWCOUNT <> @SeatCount
            THROW 50007, N'座位更新失敗，請重新選擇。', 1;

        -- 新增電影票
        INSERT INTO BookingSeat
        (
            BookingID,
            SessionSeatID,
            TicketTypeID,
            TicketNumber,
            Price,
            TicketStatus
        )
        SELECT
            @BookingID,
            ss.SessionSeatID,
            @TicketTypeID,
            CONCAT(
                'T',
                @BookingID,
                '-',
                x.SeatID,
                '-',
                REPLACE(CONVERT(VARCHAR(36), NEWID()), '-', '')
            ),
            @Price,
            'Active'
        FROM @SeatIDs x
        INNER JOIN SessionSeat ss
            ON ss.SessionID = @SessionID
           AND ss.SeatID = x.SeatID;

        -- 更新訂單金額
        UPDATE Booking
        SET TotalAmount = (
            SELECT ISNULL(SUM(Price), 0)
            FROM BookingSeat
            WHERE BookingID = @BookingID
              AND TicketStatus = 'Active'
        )
        WHERE BookingID = @BookingID;

        COMMIT TRANSACTION;

        PRINT N'訂票成功。';

    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0
            ROLLBACK TRANSACTION;

        THROW;
    END CATCH
END;

GO

USE [MovieBookingSystem_New]
GO
/****** 物件:  StoredProcedure [dbo].[usp_CancelBookingSeat]    指令碼日期: 2026/12/4 上午 12:49:23 ******/
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE    PROCEDURE [dbo].[usp_CancelBookingSeat]
    @BookingID INT,
    @MemberID INT,
    @BookingSeatID INT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    BEGIN TRY
        BEGIN TRANSACTION;

        DECLARE @SessionID INT;
        DECLARE @SessionSeatID INT;
        DECLARE @StartTime DATETIME2;
        DECLARE @OldStatus VARCHAR(20);
        DECLARE @NewStatus VARCHAR(20);
        DECLARE @TotalAmount DECIMAL(10,2);

        -- 1. 確認訂單屬於指定會員，並鎖定訂單
        SELECT
            @SessionID = SessionID,
            @OldStatus = Status
        FROM Booking WITH (UPDLOCK, HOLDLOCK)
        WHERE BookingID = @BookingID
          AND MemberID = @MemberID;

        IF @SessionID IS NULL
            THROW 50010, N'找不到訂單或無權限取消。', 1;

        IF @OldStatus = 'Cancelled'
            THROW 50011, N'此訂單已全部取消。', 1;

        -- 2. 確認電影票屬於這筆訂單且仍有效
        SELECT @SessionSeatID = SessionSeatID
        FROM BookingSeat WITH (UPDLOCK, HOLDLOCK)
        WHERE BookingSeatID = @BookingSeatID
          AND BookingID = @BookingID
          AND TicketStatus = 'Active';

        IF @SessionSeatID IS NULL
            THROW 50012, N'找不到有效的電影票。', 1;

        -- 3. 取得電影開演時間
        SELECT @StartTime = StartTime
        FROM MovieSession
        WHERE SessionID = @SessionID;

        IF @StartTime IS NULL
            THROW 50013, N'找不到電影場次。', 1;

        -- 4. 電影開演後禁止取消
        IF SYSDATETIME() >= @StartTime
            THROW 50014, N'電影已經開演，不能取消票券。', 1;

        -- 5. 取消票券
        UPDATE BookingSeat
        SET TicketStatus = 'Cancelled'
        WHERE BookingSeatID = @BookingSeatID
          AND TicketStatus = 'Active';

        IF @@ROWCOUNT <> 1
            THROW 50015, N'取消票券失敗。', 1;

        -- 6. 釋放座位
        UPDATE SessionSeat
        SET Status = 'Available'
        WHERE SessionSeatID = @SessionSeatID
          AND Status = 'Sold';

        IF @@ROWCOUNT <> 1
            THROW 50016, N'座位狀態更新失敗。', 1;

        -- 7. 重新計算訂單金額
        SELECT @TotalAmount = ISNULL(SUM(Price), 0)
        FROM BookingSeat
        WHERE BookingID = @BookingID
          AND TicketStatus = 'Active';

        -- 8. 更新訂單狀態
        SET @NewStatus =
            CASE
                WHEN @TotalAmount = 0 THEN 'Cancelled'
                ELSE 'PartiallyCancelled'
            END;

        UPDATE Booking
        SET TotalAmount = @TotalAmount,
            Status = @NewStatus
        WHERE BookingID = @BookingID;

        -- 9. 寫入訂單狀態紀錄
        IF @OldStatus <> @NewStatus
        BEGIN
            INSERT INTO OrderStatusLog
                (BookingID, OperatorID, OldStatus, NewStatus)
            VALUES
                (@BookingID, @MemberID, @OldStatus, @NewStatus);
        END;

        COMMIT TRANSACTION;

        SELECT
            @BookingID AS BookingID,
            @BookingSeatID AS CancelledTicketID,
            @NewStatus AS BookingStatus,
            @TotalAmount AS RemainingAmount,
            N'票券取消成功。' AS ResultMessage;

    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0
            ROLLBACK TRANSACTION;

        THROW;
    END CATCH;
END;
GO

GO
-- ===== upgrade_payment.sql =====
-- 付款方式升級腳本：請在 test.sql 之後執行（可重複執行）
-- 本系統的付款方式只有「臨櫃付款」（Counter）：訂票後到影城櫃台取票並付款。
USE MovieBookingSystem_New;
GO
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

-- 訂單付款方式
IF COL_LENGTH('Booking', 'PaymentMethod') IS NULL
    ALTER TABLE Booking ADD PaymentMethod VARCHAR(20) NOT NULL
        CONSTRAINT DF_Booking_PaymentMethod DEFAULT 'Counter'
        CONSTRAINT CK_Booking_PaymentMethod CHECK (PaymentMethod = 'Counter');
GO

GO
-- ===== upgrade_cinemas.sql =====
-- 多影城升級腳本：請在 test.sql、upgrade_payment.sql 之後執行（可重複執行）
-- 影城名稱與地址為真實資料；影廳、座位、場次、票價與範例電影皆為模擬資料
USE MovieBookingSystem_New;
GO
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

-- ===== 1. 新欄位 =====
IF COL_LENGTH('Cinema', 'Region') IS NULL
    ALTER TABLE Cinema ADD Region NVARCHAR(10) NOT NULL
        CONSTRAINT DF_Cinema_Region DEFAULT N'台北市';
GO
IF COL_LENGTH('Theater', 'HallType') IS NULL
    ALTER TABLE Theater ADD HallType NVARCHAR(10) NOT NULL
        CONSTRAINT DF_Theater_HallType DEFAULT N'一般'
        CONSTRAINT CK_Theater_HallType CHECK (HallType IN (N'一般', N'IMAX', N'4DX'));
GO
IF COL_LENGTH('Seat', 'SeatType') IS NULL
    ALTER TABLE Seat ADD SeatType VARCHAR(15) NOT NULL
        CONSTRAINT DF_Seat_SeatType DEFAULT 'Standard'
        CONSTRAINT CK_Seat_SeatType CHECK (SeatType IN ('Standard', 'Wheelchair'));
GO
IF COL_LENGTH('Seat', 'AisleAfter') IS NULL
    ALTER TABLE Seat ADD AisleAfter BIT NOT NULL
        CONSTRAINT DF_Seat_AisleAfter DEFAULT 0;
GO

-- ===== 2. 影城與影廳 =====
CREATE TABLE #Hall (
    CinemaName NVARCHAR(100), Region NVARCHAR(10), Address NVARCHAR(255), Phone VARCHAR(20),
    TheaterName NVARCHAR(50), HallType NVARCHAR(10), RowCnt INT, ColCnt INT
);

INSERT INTO #Hall VALUES
(N'台北信義威秀', N'台北市', N'台北市信義區松壽路18號', '02-87805566', N'第1廳', N'一般', 6, 8),
(N'台北信義威秀', N'台北市', N'台北市信義區松壽路18號', '02-87805566', N'第2廳', N'一般', 6, 8),
(N'台北信義威秀', N'台北市', N'台北市信義區松壽路18號', '02-87805566', N'第3廳', N'IMAX', 10, 12),
(N'台北信義威秀', N'台北市', N'台北市信義區松壽路18號', '02-87805566', N'第4廳', N'4DX', 6, 10),
(N'台北京站威秀', N'台北市', N'台北市大同區市民大道一段209號5樓', '02-25525511', N'第1廳', N'一般', 8, 10),
(N'台北京站威秀', N'台北市', N'台北市大同區市民大道一段209號5樓', '02-25525511', N'第2廳', N'一般', 6, 8),
(N'台北京站威秀', N'台北市', N'台北市大同區市民大道一段209號5樓', '02-25525511', N'第3廳', N'4DX', 6, 10),
(N'板橋大遠百威秀', N'新北市', N'新北市板橋區新站路28號', '02-77380088', N'第1廳', N'一般', 6, 8),
(N'板橋大遠百威秀', N'新北市', N'新北市板橋區新站路28號', '02-77380088', N'第2廳', N'一般', 8, 10),
(N'板橋大遠百威秀', N'新北市', N'新北市板橋區新站路28號', '02-77380088', N'第3廳', N'IMAX', 10, 12),
(N'中和環球威秀', N'新北市', N'新北市中和區中山路三段122號4樓', '02-82266063', N'第1廳', N'一般', 8, 10),
(N'中和環球威秀', N'新北市', N'新北市中和區中山路三段122號4樓', '02-82266063', N'第2廳', N'一般', 6, 8),
(N'中和環球威秀', N'新北市', N'新北市中和區中山路三段122號4樓', '02-82266063', N'第3廳', N'一般', 6, 10),
(N'台中大遠百威秀', N'台中市', N'台中市西屯區臺灣大道三段251號13樓', '04-22588511', N'第1廳', N'IMAX', 10, 12),
(N'台中大遠百威秀', N'台中市', N'台中市西屯區臺灣大道三段251號13樓', '04-22588511', N'第2廳', N'一般', 8, 10),
(N'台中大遠百威秀', N'台中市', N'台中市西屯區臺灣大道三段251號13樓', '04-22588511', N'第3廳', N'一般', 6, 8),
(N'高雄大遠百威秀', N'高雄市', N'高雄市苓雅區三多四路21號13樓', '07-3345566', N'第1廳', N'一般', 8, 10),
(N'高雄大遠百威秀', N'高雄市', N'高雄市苓雅區三多四路21號13樓', '07-3345566', N'第2廳', N'一般', 6, 8),
(N'高雄大遠百威秀', N'高雄市', N'高雄市苓雅區三多四路21號13樓', '07-3345566', N'第3廳', N'4DX', 6, 10);

INSERT INTO Cinema (CinemaName, Address, Phone, Region)
SELECT DISTINCT h.CinemaName, h.Address, h.Phone, h.Region
FROM #Hall h
WHERE NOT EXISTS (SELECT 1 FROM Cinema c WHERE c.CinemaName = h.CinemaName);

UPDATE c SET c.Region = h.Region
FROM Cinema c INNER JOIN #Hall h ON h.CinemaName = c.CinemaName;

INSERT INTO Theater (CinemaID, TheaterName, HallType)
SELECT c.CinemaID, h.TheaterName, h.HallType
FROM #Hall h
INNER JOIN Cinema c ON c.CinemaName = h.CinemaName
WHERE NOT EXISTS (SELECT 1 FROM Theater t
                  WHERE t.CinemaID = c.CinemaID AND t.TheaterName = h.TheaterName);

-- ===== 3. 座位（A 排起；靠走道、最後一排兩個無障礙座位） =====
;WITH N AS (SELECT n FROM (VALUES (1),(2),(3),(4),(5),(6),(7),(8),(9),(10),(11),(12)) v(n))
INSERT INTO Seat (TheaterID, RowLabel, SeatNumber)
SELECT t.TheaterID, CHAR(64 + r.n), s.n
FROM #Hall h
INNER JOIN Cinema c ON c.CinemaName = h.CinemaName
INNER JOIN Theater t ON t.CinemaID = c.CinemaID AND t.TheaterName = h.TheaterName
INNER JOIN N r ON r.n <= h.RowCnt
INNER JOIN N s ON s.n <= h.ColCnt
WHERE NOT EXISTS (SELECT 1 FROM Seat x
                  WHERE x.TheaterID = t.TheaterID AND x.RowLabel = CHAR(64 + r.n) AND x.SeatNumber = s.n);

UPDATE x
SET x.AisleAfter = CASE WHEN x.SeatNumber IN (2, h.ColCnt - 2) THEN 1 ELSE 0 END,
    x.SeatType = CASE WHEN x.RowLabel = CHAR(64 + h.RowCnt) AND x.SeatNumber <= 2
                      THEN 'Wheelchair' ELSE 'Standard' END
FROM Seat x
INNER JOIN Theater t ON t.TheaterID = x.TheaterID
INNER JOIN Cinema c ON c.CinemaID = t.CinemaID
INNER JOIN #Hall h ON h.CinemaName = c.CinemaName AND h.TheaterName = t.TheaterName;

-- 既有場次補上新增的座位
INSERT INTO SessionSeat (SessionID, SeatID)
SELECT ms.SessionID, s.SeatID
FROM MovieSession ms
INNER JOIN Seat s ON s.TheaterID = ms.TheaterID
WHERE NOT EXISTS (SELECT 1 FROM SessionSeat ss
                  WHERE ss.SessionID = ms.SessionID AND ss.SeatID = s.SeatID);

DROP TABLE #Hall;
GO

-- ===== 4. 範例電影（虛構，之後換成 TMDB 資料） =====
INSERT INTO Movie (Title, Rating, Description, Duration, ReleaseDate, IsPublished)
SELECT v.Title, v.Rating, v.Description, v.Duration, v.ReleaseDate, 1
FROM (VALUES
    (N'星海救援', N'保護級', N'太空站失聯後，一支救援小隊深入未知星域。', 135, CAST('2026-11-20' AS DATE)),
    (N'毛毛大冒險', N'普遍級', N'一隻走失的小狗橫越城市尋找回家的路，適合闔家觀賞的溫馨動畫。', 95, '2026-11-27'),
    (N'午夜房客', N'輔導十五歲級', N'老公寓的新房客發現，隔壁房間每到午夜就傳出敲牆聲。', 108, '2026-12-04'),
    (N'笑鬧辦公室', N'普遍級', N'菜鳥主管與一群怪同事的爆笑日常。', 102, '2026-11-13'),
    (N'龍之谷傳說', N'保護級', N'少女為了拯救村莊，踏上尋找古龍的旅程。', 142, '2026-12-18'),
    (N'雨後的約定', N'普遍級', N'分開十年的兩人在家鄉重逢，重新面對當年的承諾。', 116, '2026-12-25')
) AS v(Title, Rating, Description, Duration, ReleaseDate)
WHERE NOT EXISTS (SELECT 1 FROM Movie m WHERE m.Title = v.Title);

INSERT INTO MovieGenre (MovieID, GenreID)
SELECT m.MovieID, g.GenreID
FROM (VALUES
    (N'星海救援', N'科幻'), (N'星海救援', N'冒險'),
    (N'毛毛大冒險', N'動畫'), (N'毛毛大冒險', N'冒險'),
    (N'午夜房客', N'恐怖'), (N'午夜房客', N'驚悚與懸疑'),
    (N'笑鬧辦公室', N'喜劇'),
    (N'龍之谷傳說', N'奇幻'), (N'龍之谷傳說', N'冒險'),
    (N'雨後的約定', N'愛情'), (N'雨後的約定', N'劇情')
) AS v(Title, GenreName)
INNER JOIN Movie m ON m.Title = v.Title
INNER JOIN Genre g ON g.GenreName = v.GenreName
WHERE NOT EXISTS (SELECT 1 FROM MovieGenre x WHERE x.MovieID = m.MovieID AND x.GenreID = g.GenreID);
GO

-- ===== 5. 自動產生場次 =====
-- 每廳每天最多 4 場（間隔 3.5 小時），已有場次重疊的時段會跳過
CREATE OR ALTER PROCEDURE usp_GenerateSessions
    @Days INT = 14
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @New TABLE (SessionID INT PRIMARY KEY, TheaterID INT);

    BEGIN TRANSACTION;

    ;WITH DayList AS (
        SELECT 0 AS n
        UNION ALL
        SELECT n + 1 FROM DayList WHERE n + 1 < @Days
    ),
    Slot AS (
        SELECT * FROM (VALUES (0, 600), (1, 810), (2, 1020), (3, 1230)) v(slot, mins)
    )
    INSERT INTO MovieSession (MovieID, TheaterID, StartTime, TicketBasePrice)
    OUTPUT INSERTED.SessionID, INSERTED.TheaterID INTO @New
    SELECT m.MovieID, t.TheaterID, x.StartTime,
           CASE t.HallType WHEN N'IMAX' THEN 420 WHEN N'4DX' THEN 450 ELSE 300 END
    FROM Theater t
    CROSS JOIN DayList d
    CROSS JOIN Slot s
    CROSS APPLY (SELECT DATEADD(DAY, d.n, CAST(GETDATE() AS DATE)) AS ShowDate) day_
    CROSS APPLY (SELECT DATEADD(MINUTE, s.mins, CAST(day_.ShowDate AS DATETIME2)) AS StartTime) x
    CROSS APPLY (
        -- 當天已上映的電影輪流排片
        SELECT MovieID, Duration,
               ROW_NUMBER() OVER (ORDER BY MovieID) - 1 AS rn,
               COUNT(*) OVER () AS cnt
        FROM Movie
        WHERE IsPublished = 1 AND ReleaseDate <= day_.ShowDate AND Duration <= 195
    ) m
    WHERE m.rn = (t.TheaterID + DATEDIFF(DAY, '2026-01-01', day_.ShowDate) + s.slot) % m.cnt
      AND x.StartTime > SYSDATETIME()
      AND NOT EXISTS (
          SELECT 1
          FROM MovieSession o
          INNER JOIN Movie om ON om.MovieID = o.MovieID
          WHERE o.TheaterID = t.TheaterID
            AND o.StartTime < DATEADD(MINUTE, m.Duration + 15, x.StartTime)
            AND DATEADD(MINUTE, om.Duration + 15, o.StartTime) > x.StartTime
      )
    OPTION (MAXRECURSION 366);

    INSERT INTO SessionSeat (SessionID, SeatID)
    SELECT n.SessionID, s.SeatID
    FROM @New n
    INNER JOIN Seat s ON s.TheaterID = n.TheaterID;

    COMMIT TRANSACTION;

    SELECT COUNT(*) AS NewSessions FROM @New;
END;
GO

EXEC usp_GenerateSessions @Days = 14;
GO

GO
-- ===== upgrade_reports.sql =====
-- 營收報表：View 與 Index（可重複執行）
USE MovieBookingSystem_New;
GO
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

-- 每一張「有效」電影票一列，並接上電影、影城、場次資訊（JOIN 六張表）
CREATE OR ALTER VIEW vw_TicketSales
AS
SELECT bs.BookingSeatID, b.BookingID, bs.Price,
       m.MovieID, m.Title AS MovieTitle,
       c.CinemaID, c.CinemaName, c.Region,
       t.HallType, ms.SessionID, ms.StartTime, tt.TypeName
FROM BookingSeat bs
INNER JOIN Booking b       ON b.BookingID = bs.BookingID
INNER JOIN MovieSession ms ON ms.SessionID = b.SessionID
INNER JOIN Movie m         ON m.MovieID = ms.MovieID
INNER JOIN Theater t       ON t.TheaterID = ms.TheaterID
INNER JOIN Cinema c        ON c.CinemaID = t.CinemaID
INNER JOIN TicketType tt   ON tt.TicketTypeID = bs.TicketTypeID
WHERE bs.TicketStatus = 'Active';
GO

-- 報表常依訂單找票券；INCLUDE 讓查詢不必回到資料表讀取其他欄位
IF NOT EXISTS (SELECT 1 FROM sys.indexes
               WHERE name = 'IX_BookingSeat_Booking' AND object_id = OBJECT_ID('BookingSeat'))
    CREATE INDEX IX_BookingSeat_Booking
    ON BookingSeat (BookingID)
    INCLUDE (Price, TicketStatus, TicketTypeID);
GO

GO
-- ===== upgrade_ai.sql =====
-- AI 助理（RAG）用的資料表與 View（需要 SQL Server 2025 的 VECTOR 型別；可重複執行）
USE MovieBookingSystem_New;
GO
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

-- 客服規定
IF OBJECT_ID('FaqRule') IS NULL
    CREATE TABLE FaqRule (
        RuleID INT IDENTITY(1,1) PRIMARY KEY,
        Title NVARCHAR(50) NOT NULL CONSTRAINT UQ_FaqRule_Title UNIQUE,
        Content NVARCHAR(500) NOT NULL
    );
GO

-- 向量索引資料：Content 是產生向量時的原文，用來判斷是否需要重做
IF OBJECT_ID('AiDocument') IS NULL
    CREATE TABLE AiDocument (
        DocKey VARCHAR(20) PRIMARY KEY,
        Content NVARCHAR(MAX) NOT NULL,
        Embedding VECTOR(768) NOT NULL
    );
GO

-- 規定內容必須和系統實際行為一致
INSERT INTO FaqRule (Title, Content)
SELECT v.Title, v.Content
FROM (VALUES
    (N'退票規定', N'電影開演前可以在「票匣」點「查看」逐張取消票券；電影開演後不得取消。'),
    (N'退款方式', N'本系統採臨櫃付款，訂票時不需要付款，所以取消票券不需要退款，座位會釋出給其他人訂。'),
    (N'購票張數', N'每筆訂單最多 6 張票，同一筆訂單的每個座位可以選不同票種。'),
    (N'購票流程', N'先登入會員，到「快速訂票」或電影的「訂票」按鈕，依序選日期、地區、影城、場次、張數，再選座位與票種，確認後即完成訂票，付款在取票時到影城櫃台辦理。'),
    (N'付款方式', N'付款方式只有臨櫃付款：訂票完成後，請到影城櫃台取票並付款。'),
    (N'無障礙座位', N'座位圖上有輪椅圖示的是無障礙座位，請留給有需要的觀眾。'),
    (N'會員資料', N'登入後點左上角會員圖示，可以修改姓名、電話與密碼；Email 不能修改。')
) AS v(Title, Content)
WHERE NOT EXISTS (SELECT 1 FROM FaqRule f WHERE f.Title = v.Title);
GO

-- AI 可以引用的所有文字：電影、規定、影城、票種
CREATE OR ALTER VIEW vw_AiSource
AS
SELECT CAST(CONCAT('movie-', m.MovieID) AS VARCHAR(20)) AS DocKey,
       m.MovieID,
       CAST(CONCAT(N'電影：', m.Title,
              N'。類型：', ISNULL(g.Genres, N'未分類'),
              N'。分級：', m.Rating,
              N'。片長：', m.Duration, N' 分鐘。上映日期：', CONVERT(CHAR(10), m.ReleaseDate, 23),
              N'。簡介：', ISNULL(NULLIF(m.Description, N''), N'無')) AS NVARCHAR(MAX)) AS Content
FROM Movie m
OUTER APPLY (
    SELECT STRING_AGG(ge.GenreName, N'、') WITHIN GROUP (ORDER BY ge.GenreID) AS Genres
    FROM MovieGenre mg
    INNER JOIN Genre ge ON ge.GenreID = mg.GenreID
    WHERE mg.MovieID = m.MovieID
) g
WHERE m.IsPublished = 1

UNION ALL
SELECT CAST(CONCAT('rule-', RuleID) AS VARCHAR(20)), NULL,
       CAST(CONCAT(Title, N'：', Content) AS NVARCHAR(MAX))
FROM FaqRule

UNION ALL
SELECT CAST(CONCAT('cinema-', c.CinemaID) AS VARCHAR(20)), NULL,
       CAST(CONCAT(N'影城：', c.CinemaName, N'（', c.Region, N'）。地址：', c.Address,
              N'。電話：', ISNULL(c.Phone, N'無'), N'。影廳類型：',
              (SELECT STRING_AGG(h.HallType, N'、')
               FROM (SELECT DISTINCT HallType FROM Theater WHERE CinemaID = c.CinemaID) h)) AS NVARCHAR(MAX))
FROM Cinema c
WHERE c.IsActive = 1

UNION ALL
SELECT CAST('price' AS VARCHAR(20)), NULL,
       CAST(CONCAT(N'票價：一般廳全票 300 元、IMAX 廳 420 元、4DX 廳 450 元（實際以場次顯示為準）。票種折扣：',
              STRING_AGG(CONCAT(TypeName, N' ', CAST(DiscountRate * 100 AS INT), N'%'), N'、')) AS NVARCHAR(MAX))
FROM TicketType
WHERE IsActive = 1;
GO

GO
-- ===== upgrade_admin.sql =====
-- 年齡限制與管理員功能升級腳本：請在 upgrade_ai.sql 之後執行（可重複執行）
USE MovieBookingSystem_New;
GO
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

-- 會員生日（舊會員為 NULL，訂限制級電影時才要求補填）
IF COL_LENGTH('Member', 'BirthDate') IS NULL
    ALTER TABLE Member ADD BirthDate DATE NULL;
GO

-- 管理員取消訂單中的指定票券
-- 規則與會員取消相同（開演後不可取消），差別是不檢查訂單擁有者，
-- 並把操作者與原因寫進 OrderStatusLog / AdminLog
CREATE OR ALTER PROCEDURE dbo.usp_AdminCancelBookingSeat
    @BookingID INT,
    @AdminID INT,
    @BookingSeatID INT,
    @Reason NVARCHAR(100) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    BEGIN TRY
        BEGIN TRANSACTION;

        DECLARE @SessionID INT, @SessionSeatID INT, @StartTime DATETIME2;
        DECLARE @OldStatus VARCHAR(20), @NewStatus VARCHAR(20);
        DECLARE @TotalAmount DECIMAL(10,2), @BookingCode VARCHAR(30), @SeatName NVARCHAR(20);

        IF NOT EXISTS (SELECT 1 FROM Member WHERE MemberID = @AdminID AND Role = 'Admin')
            THROW 50020, N'只有管理員可以執行此操作。', 1;

        -- 1. 鎖定訂單
        SELECT @SessionID = SessionID, @OldStatus = Status, @BookingCode = BookingCode
        FROM Booking WITH (UPDLOCK, HOLDLOCK)
        WHERE BookingID = @BookingID;

        IF @SessionID IS NULL
            THROW 50010, N'找不到訂單。', 1;

        IF @OldStatus = 'Cancelled'
            THROW 50011, N'此訂單已全部取消。', 1;

        -- 2. 確認票券屬於這筆訂單且仍有效
        SELECT @SessionSeatID = bs.SessionSeatID,
               @SeatName = CONCAT(s.RowLabel, s.SeatNumber)
        FROM BookingSeat bs WITH (UPDLOCK, HOLDLOCK)
        INNER JOIN SessionSeat ss ON ss.SessionSeatID = bs.SessionSeatID
        INNER JOIN Seat s ON s.SeatID = ss.SeatID
        WHERE bs.BookingSeatID = @BookingSeatID
          AND bs.BookingID = @BookingID
          AND bs.TicketStatus = 'Active';

        IF @SessionSeatID IS NULL
            THROW 50012, N'找不到有效的電影票。', 1;

        -- 3. 電影開演後禁止取消
        SELECT @StartTime = StartTime FROM MovieSession WHERE SessionID = @SessionID;

        IF SYSDATETIME() >= @StartTime
            THROW 50014, N'電影已經開演，不能取消票券。', 1;

        -- 4. 取消票券（臨櫃付款，不需要退款）
        UPDATE BookingSeat
        SET TicketStatus = 'Cancelled'
        WHERE BookingSeatID = @BookingSeatID AND TicketStatus = 'Active';

        IF @@ROWCOUNT <> 1
            THROW 50015, N'取消票券失敗。', 1;

        -- 5. 釋放座位
        UPDATE SessionSeat
        SET Status = 'Available'
        WHERE SessionSeatID = @SessionSeatID AND Status = 'Sold';

        IF @@ROWCOUNT <> 1
            THROW 50016, N'座位狀態更新失敗。', 1;

        -- 6. 重新計算訂單金額與狀態
        SELECT @TotalAmount = ISNULL(SUM(Price), 0)
        FROM BookingSeat
        WHERE BookingID = @BookingID AND TicketStatus = 'Active';

        SET @NewStatus = CASE WHEN @TotalAmount = 0 THEN 'Cancelled' ELSE 'PartiallyCancelled' END;

        UPDATE Booking
        SET TotalAmount = @TotalAmount, Status = @NewStatus
        WHERE BookingID = @BookingID;

        -- 7. 紀錄
        IF @OldStatus <> @NewStatus
            INSERT INTO OrderStatusLog (BookingID, OperatorID, OldStatus, NewStatus)
            VALUES (@BookingID, @AdminID, @OldStatus, @NewStatus);

        INSERT INTO AdminLog (AdminID, Action)
        VALUES (@AdminID, LEFT(CONCAT(N'取消訂單 ', @BookingCode, N' 座位 ', @SeatName,
                                      N'：', ISNULL(NULLIF(@Reason, N''), N'未填原因')), 200));

        COMMIT TRANSACTION;

        SELECT @BookingID AS BookingID, @NewStatus AS BookingStatus, @TotalAmount AS RemainingAmount;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0
            ROLLBACK TRANSACTION;

        THROW;
    END CATCH;
END;
GO

-- 會員取消票券：取消規則改為「開演後不可取消」（舊資料庫也套用這個版本）
CREATE OR ALTER PROCEDURE [dbo].[usp_CancelBookingSeat]
    @BookingID INT,
    @MemberID INT,
    @BookingSeatID INT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    BEGIN TRY
        BEGIN TRANSACTION;

        DECLARE @SessionID INT;
        DECLARE @SessionSeatID INT;
        DECLARE @StartTime DATETIME2;
        DECLARE @OldStatus VARCHAR(20);
        DECLARE @NewStatus VARCHAR(20);
        DECLARE @TotalAmount DECIMAL(10,2);

        -- 1. 確認訂單屬於指定會員，並鎖定訂單
        SELECT
            @SessionID = SessionID,
            @OldStatus = Status
        FROM Booking WITH (UPDLOCK, HOLDLOCK)
        WHERE BookingID = @BookingID
          AND MemberID = @MemberID;

        IF @SessionID IS NULL
            THROW 50010, N'找不到訂單或無權限取消。', 1;

        IF @OldStatus = 'Cancelled'
            THROW 50011, N'此訂單已全部取消。', 1;

        -- 2. 確認電影票屬於這筆訂單且仍有效
        SELECT @SessionSeatID = SessionSeatID
        FROM BookingSeat WITH (UPDLOCK, HOLDLOCK)
        WHERE BookingSeatID = @BookingSeatID
          AND BookingID = @BookingID
          AND TicketStatus = 'Active';

        IF @SessionSeatID IS NULL
            THROW 50012, N'找不到有效的電影票。', 1;

        -- 3. 取得電影開演時間
        SELECT @StartTime = StartTime
        FROM MovieSession
        WHERE SessionID = @SessionID;

        IF @StartTime IS NULL
            THROW 50013, N'找不到電影場次。', 1;

        -- 4. 電影開演後禁止取消
        IF SYSDATETIME() >= @StartTime
            THROW 50014, N'電影已經開演，不能取消票券。', 1;

        -- 5. 取消票券
        UPDATE BookingSeat
        SET TicketStatus = 'Cancelled'
        WHERE BookingSeatID = @BookingSeatID
          AND TicketStatus = 'Active';

        IF @@ROWCOUNT <> 1
            THROW 50015, N'取消票券失敗。', 1;

        -- 6. 釋放座位
        UPDATE SessionSeat
        SET Status = 'Available'
        WHERE SessionSeatID = @SessionSeatID
          AND Status = 'Sold';

        IF @@ROWCOUNT <> 1
            THROW 50016, N'座位狀態更新失敗。', 1;

        -- 7. 重新計算訂單金額
        SELECT @TotalAmount = ISNULL(SUM(Price), 0)
        FROM BookingSeat
        WHERE BookingID = @BookingID
          AND TicketStatus = 'Active';

        -- 8. 更新訂單狀態
        SET @NewStatus =
            CASE
                WHEN @TotalAmount = 0 THEN 'Cancelled'
                ELSE 'PartiallyCancelled'
            END;

        UPDATE Booking
        SET TotalAmount = @TotalAmount,
            Status = @NewStatus
        WHERE BookingID = @BookingID;

        -- 9. 寫入訂單狀態紀錄
        IF @OldStatus <> @NewStatus
        BEGIN
            INSERT INTO OrderStatusLog
                (BookingID, OperatorID, OldStatus, NewStatus)
            VALUES
                (@BookingID, @MemberID, @OldStatus, @NewStatus);
        END;

        COMMIT TRANSACTION;

        SELECT
            @BookingID AS BookingID,
            @BookingSeatID AS CancelledTicketID,
            @NewStatus AS BookingStatus,
            @TotalAmount AS RemainingAmount,
            N'票券取消成功。' AS ResultMessage;

    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0
            ROLLBACK TRANSACTION;

        THROW;
    END CATCH;
END;
GO

-- 讓既有資料庫的說明文字和新規則一致
UPDATE FaqRule SET Content = N'電影開演前可以在「票匣」點「查看」逐張取消票券；電影開演後不得取消。'
WHERE Title = N'退票規定';
GO


GO
-- ===== upgrade_counter.sql =====
-- 改成臨櫃付款：把舊資料庫（有儲值金、信用卡、LINE PAY、最新消息的版本）升級（可重複執行）
-- 全新安裝時 upgrade_payment.sql 已經是最終結構，這支腳本不會做任何事。
USE MovieBookingSystem_New;
GO
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

-- 1. 訂單付款方式：舊的三種方式限制拿掉，所有訂單統一改成臨櫃付款
IF EXISTS (SELECT 1 FROM sys.check_constraints
           WHERE name = 'CK_Booking_PaymentMethod' AND definition LIKE '%StoredValue%')
    ALTER TABLE Booking DROP CONSTRAINT CK_Booking_PaymentMethod;
GO

UPDATE Booking SET PaymentMethod = 'Counter'
WHERE PaymentMethod IS NULL OR PaymentMethod <> 'Counter';
GO

ALTER TABLE Booking ALTER COLUMN PaymentMethod VARCHAR(20) NOT NULL;
GO

IF NOT EXISTS (SELECT 1 FROM sys.default_constraints WHERE name = 'DF_Booking_PaymentMethod')
    ALTER TABLE Booking ADD CONSTRAINT DF_Booking_PaymentMethod DEFAULT 'Counter' FOR PaymentMethod;
GO

IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = 'CK_Booking_PaymentMethod')
    ALTER TABLE Booking ADD CONSTRAINT CK_Booking_PaymentMethod CHECK (PaymentMethod = 'Counter');
GO

-- 2. 不再有儲值金：移除退款 Trigger 與會員餘額欄位
DROP TRIGGER IF EXISTS trg_BookingSeat_Refund;
GO

IF EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = 'CK_Member_Balance')
    ALTER TABLE Member DROP CONSTRAINT CK_Member_Balance;
GO

IF EXISTS (SELECT 1 FROM sys.default_constraints WHERE name = 'DF_Member_Balance')
    ALTER TABLE Member DROP CONSTRAINT DF_Member_Balance;
GO

IF COL_LENGTH('Member', 'Balance') IS NOT NULL
    ALTER TABLE Member DROP COLUMN Balance;
GO

-- 3. 移除最新消息
DROP TABLE IF EXISTS News;
GO

-- 4. AI 客服的規定改成和新做法一致
UPDATE FaqRule SET Content = N'本系統採臨櫃付款，訂票時不需要付款，所以取消票券不需要退款，座位會釋出給其他人訂。'
WHERE Title = N'退款方式';

UPDATE FaqRule SET Content = N'先登入會員，到「快速訂票」或電影的「訂票」按鈕，依序選日期、地區、影城、場次、張數，再選座位與票種，確認後即完成訂票，付款在取票時到影城櫃台辦理。'
WHERE Title = N'購票流程';

UPDATE FaqRule SET Content = N'付款方式只有臨櫃付款：訂票完成後，請到影城櫃台取票並付款。'
WHERE Title = N'付款方式';
GO

GO
-- ===== upgrade_bcnf.sql =====
-- BCNF 修正：SessionSeat 加流水號主鍵，BookingSeat 改成只記 SessionSeatID（可重複執行）
-- 原本 BookingSeat 同時存 BookingID 與 SessionID，而 BookingID -> SessionID，違反 BCNF。
-- 改後 BookingSeat 不再存 SessionID / SeatID，座位由 SessionSeatID 對應到 (場次, 座位)。
-- 全新安裝時 test.sql 已是新結構，這支腳本不會做任何事。
-- 舊資料庫執行完之後，請再執行 upgrade_admin.sql（更新取消票券的預存程序）。
USE MovieBookingSystem_New;
GO
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

IF COL_LENGTH('BookingSeat', 'SessionID') IS NOT NULL
BEGIN
    BEGIN TRANSACTION;

    -- 1. 先拿掉舊的外鍵與索引
    IF EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = 'FK_BookingSeat_SessionSeat')
        ALTER TABLE BookingSeat DROP CONSTRAINT FK_BookingSeat_SessionSeat;
    DROP INDEX IF EXISTS UX_BookingSeat_ActiveSeat ON BookingSeat;

    -- 2. SessionSeat：新增流水號當主鍵，(SessionID, SeatID) 改為唯一
    IF COL_LENGTH('SessionSeat', 'SessionSeatID') IS NULL
        EXEC (N'ALTER TABLE SessionSeat ADD SessionSeatID INT IDENTITY(1,1) NOT NULL');
    ALTER TABLE SessionSeat DROP CONSTRAINT PK_SessionSeat;
    EXEC (N'ALTER TABLE SessionSeat ADD CONSTRAINT PK_SessionSeat PRIMARY KEY (SessionSeatID)');
    EXEC (N'ALTER TABLE SessionSeat ADD CONSTRAINT UQ_SessionSeat_Seat UNIQUE (SessionID, SeatID)');

    -- 3. BookingSeat：用 SessionSeatID 取代 SessionID + SeatID
    EXEC (N'ALTER TABLE BookingSeat ADD SessionSeatID INT NULL');
    EXEC (N'UPDATE bs SET bs.SessionSeatID = ss.SessionSeatID
            FROM BookingSeat bs
            INNER JOIN SessionSeat ss ON ss.SessionID = bs.SessionID AND ss.SeatID = bs.SeatID');
    EXEC (N'ALTER TABLE BookingSeat ALTER COLUMN SessionSeatID INT NOT NULL');
    EXEC (N'ALTER TABLE BookingSeat ADD CONSTRAINT FK_BookingSeat_SessionSeat
            FOREIGN KEY (SessionSeatID) REFERENCES SessionSeat(SessionSeatID)');
    EXEC (N'ALTER TABLE BookingSeat DROP COLUMN SessionID, SeatID');
    EXEC (N'CREATE UNIQUE INDEX UX_BookingSeat_ActiveSeat
            ON BookingSeat(SessionSeatID) WHERE TicketStatus = ''Active''');

    COMMIT TRANSACTION;
END
GO

-- 4. 訂票預存程序改用 SessionSeatID
CREATE OR ALTER PROCEDURE [dbo].[usp_AddBookingSeats]
    @BookingID INT,
    @MemberID INT,
    @SessionID INT,
    @TicketTypeID INT,
    @SeatIDs dbo.SeatIDList READONLY
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    BEGIN TRY
        BEGIN TRANSACTION;

        DECLARE @SeatCount INT;
        DECLARE @ExistingCount INT;
        DECLARE @DiscountRate DECIMAL(5,2);
        DECLARE @BasePrice DECIMAL(10,2);
        DECLARE @Price DECIMAL(10,2);

        -- 本次購買的座位數量
        SELECT @SeatCount = COUNT(*)
        FROM @SeatIDs;

        IF @SeatCount = 0
            THROW 50001, N'請至少選擇一個座位。', 1;

        -- 鎖定訂單，避免同一訂單同時新增多批票券
        IF NOT EXISTS (
            SELECT 1
            FROM Booking WITH (UPDLOCK, HOLDLOCK)
            WHERE BookingID = @BookingID
              AND MemberID = @MemberID
              AND SessionID = @SessionID
              AND Status = 'Confirmed'
        )
            THROW 50002, N'訂單不存在或目前無法購票。', 1;

        -- 計算目前有效票數
        SELECT @ExistingCount = COUNT(*)
        FROM BookingSeat
        WHERE BookingID = @BookingID
          AND TicketStatus = 'Active';

        -- 最多六張
        IF @ExistingCount + @SeatCount > 6
            THROW 50003, N'每筆訂單最多只能購買六張電影票。', 1;

        -- 取得票種折扣
        SELECT @DiscountRate = DiscountRate
        FROM TicketType
        WHERE TicketTypeID = @TicketTypeID
          AND IsActive = 1;

        IF @DiscountRate IS NULL
            THROW 50004, N'票種不存在或已停用。', 1;

        -- 取得場次票價
        SELECT @BasePrice = TicketBasePrice
        FROM MovieSession
        WHERE SessionID = @SessionID;

        IF @BasePrice IS NULL
            THROW 50005, N'找不到電影場次。', 1;

        SET @Price = ROUND(@BasePrice * @DiscountRate, 2);

        -- 確認所有座位都屬於該場次，且目前可購買
        IF EXISTS (
            SELECT 1
            FROM @SeatIDs x
            LEFT JOIN SessionSeat ss WITH (UPDLOCK, HOLDLOCK)
                ON ss.SessionID = @SessionID
               AND ss.SeatID = x.SeatID
            WHERE ss.SeatID IS NULL
               OR ss.Status <> 'Available'
        )
            THROW 50006, N'部分座位已售出或不存在，請重新選擇。', 1;

        -- 鎖定並更新座位
        UPDATE ss
        SET Status = 'Sold'
        FROM SessionSeat ss
        INNER JOIN @SeatIDs x
            ON x.SeatID = ss.SeatID
        WHERE ss.SessionID = @SessionID
          AND ss.Status = 'Available';

        IF @@ROWCOUNT <> @SeatCount
            THROW 50007, N'座位更新失敗，請重新選擇。', 1;

        -- 新增電影票
        INSERT INTO BookingSeat
        (
            BookingID,
            SessionSeatID,
            TicketTypeID,
            TicketNumber,
            Price,
            TicketStatus
        )
        SELECT
            @BookingID,
            ss.SessionSeatID,
            @TicketTypeID,
            CONCAT(
                'T',
                @BookingID,
                '-',
                x.SeatID,
                '-',
                REPLACE(CONVERT(VARCHAR(36), NEWID()), '-', '')
            ),
            @Price,
            'Active'
        FROM @SeatIDs x
        INNER JOIN SessionSeat ss
            ON ss.SessionID = @SessionID
           AND ss.SeatID = x.SeatID;

        -- 更新訂單金額
        UPDATE Booking
        SET TotalAmount = (
            SELECT ISNULL(SUM(Price), 0)
            FROM BookingSeat
            WHERE BookingID = @BookingID
              AND TicketStatus = 'Active'
        )
        WHERE BookingID = @BookingID;

        COMMIT TRANSACTION;

        PRINT N'訂票成功。';

    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0
            ROLLBACK TRANSACTION;

        THROW;
    END CATCH
END;
GO

GO
-- ===== upgrade_demo_adult.sql =====
-- 限制級示範電影：demo 年齡限制用（可重複執行）
-- 新增一部虛構的限制級電影，並在今天起 7 天內、每天找一個沒有衝突的影廳排一場 23:00。
-- 如果之後執行 import_tmdb.ps1 重新排片，請再執行一次這支腳本。
USE MovieBookingSystem_New;
GO
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

IF NOT EXISTS (SELECT 1 FROM Movie WHERE Title = N'（範例）限制級示範片')
    INSERT INTO Movie (Title, Rating, Description, Duration, ReleaseDate, PosterURL, IsPublished)
    VALUES (N'（範例）限制級示範片', N'限制級',
            N'此為 demo 用的示範電影，用來展示限制級電影須年滿 18 歲才能訂票的規則。',
            100, DATEADD(DAY, -14, CAST(SYSDATETIME() AS DATE)), NULL, 1);
GO

DECLARE @m INT = (SELECT MovieID FROM Movie WHERE Title = N'（範例）限制級示範片');

DECLARE @c TABLE (TheaterID INT, StartTime DATETIME2);
INSERT INTO @c (TheaterID, StartTime)
SELECT th.TheaterID, DATEADD(HOUR, 23, CAST(d.Day AS DATETIME2))
FROM Theater th
CROSS JOIN (SELECT DATEADD(DAY, n, CAST(SYSDATETIME() AS DATE)) AS Day
            FROM (VALUES (0),(1),(2),(3),(4),(5),(6)) v(n)) d
WHERE DATEADD(HOUR, 23, CAST(d.Day AS DATETIME2)) > SYSDATETIME()
  AND NOT EXISTS (SELECT 1 FROM MovieSession s
                  WHERE s.TheaterID = th.TheaterID
                    AND s.StartTime BETWEEN DATEADD(MINUTE, -110, DATEADD(HOUR, 23, CAST(d.Day AS DATETIME2)))
                                        AND DATEADD(MINUTE,  110, DATEADD(HOUR, 23, CAST(d.Day AS DATETIME2))));

INSERT INTO MovieSession (MovieID, TheaterID, StartTime, TicketBasePrice, IsActive)
SELECT @m, TheaterID, StartTime, 300, 1
FROM (SELECT *, ROW_NUMBER() OVER (PARTITION BY CAST(StartTime AS DATE) ORDER BY TheaterID) AS rn FROM @c) x
WHERE rn = 1
  AND NOT EXISTS (SELECT 1 FROM MovieSession e
                  WHERE e.MovieID = @m AND CAST(e.StartTime AS DATE) = CAST(x.StartTime AS DATE));

INSERT INTO SessionSeat (SessionID, SeatID, Status)
SELECT s.SessionID, st.SeatID, 'Available'
FROM MovieSession s
INNER JOIN Seat st ON st.TheaterID = s.TheaterID
WHERE s.MovieID = @m
  AND NOT EXISTS (SELECT 1 FROM SessionSeat x WHERE x.SessionID = s.SessionID AND x.SeatID = st.SeatID);
GO
GO
PRINT N'資料庫建立完成';
GO
SET NOEXEC OFF;
GO
