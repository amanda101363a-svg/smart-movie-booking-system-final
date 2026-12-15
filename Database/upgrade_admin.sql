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

