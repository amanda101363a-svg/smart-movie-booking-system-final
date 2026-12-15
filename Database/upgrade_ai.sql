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
