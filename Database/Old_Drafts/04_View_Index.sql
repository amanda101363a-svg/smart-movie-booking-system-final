GO
CREATE VIEW vw_MovieGenres AS
SELECT
    M.MovieID,
    M.Title,
    G.GenreName
FROM Movies AS M
JOIN Movie_Genre_Map AS MGM
    ON M.MovieID = MGM.MovieID
JOIN Genres AS G
    ON MGM.GenreID = G.GenreID;
GO

SELECT * FROM vw_MovieGenres;

--建立索引，有助加速電影場次查詢
CREATE INDEX IX_Sessions_Movie_StartTime
ON Sessions (MovieID, StartTime);

--查詢MovieID = 3的電影場次
SELECT SessionID, MovieID, StartTime, Price
FROM Sessions
WHERE MovieID = 3
ORDER BY StartTime;
