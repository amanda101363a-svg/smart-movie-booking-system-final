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