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
