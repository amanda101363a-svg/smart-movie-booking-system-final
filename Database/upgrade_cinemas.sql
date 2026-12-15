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
