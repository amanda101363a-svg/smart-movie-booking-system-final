# 從 TMDB 匯入台灣現正上映與即將上映的電影，並重排尚無訂單的場次
# 權杖放在專案資料夾外面的檔案，不要上傳到 GitHub
param(
    [string]$TokenFile = (Join-Path $PSScriptRoot '..\..\secrets\tmdb-token.txt'),
    [string]$Server = 'localhost\SQLEXPRESS'
)

$ErrorActionPreference = 'Stop'
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

$token = "$(Get-Content -LiteralPath $TokenFile -Raw)".Trim()
if (-not $token) { throw "請先把 TMDB 讀取存取權杖貼到 $TokenFile" }

function Get-Tmdb($path) {
    $response = Invoke-WebRequest -UseBasicParsing -Uri "https://api.themoviedb.org/3/$path" `
        -Headers @{ Authorization = "Bearer $token" }
    # PowerShell 5.1 需自行用 UTF-8 解碼，否則中文會變亂碼
    [Text.Encoding]::UTF8.GetString($response.RawContentStream.ToArray()) | ConvertFrom-Json
}

$genreMap = @{ 28='動作'; 14='奇幻'; 878='科幻'; 35='喜劇'; 27='恐怖'; 53='驚悚與懸疑'; 9648='驚悚與懸疑'
               16='動畫'; 12='冒險'; 18='劇情'; 10749='愛情' }
$ratingMap = @{ '0+'='普遍級'; '普'='普遍級'; '6+'='保護級'; '護'='保護級'; '12+'='輔導十二歲級'
                '15+'='輔導十五歲級'; '18+'='限制級'; '限'='限制級' }

$today = (Get-Date).Date
$wanted = @()
$wanted += (Get-Tmdb 'movie/now_playing?language=zh-TW&region=TW').results | Select-Object -First 10
$wanted += (Get-Tmdb 'movie/upcoming?language=zh-TW&region=TW').results | Select-Object -First 10
$ids = $wanted | ForEach-Object { $_.id } | Select-Object -Unique

$movies = foreach ($id in $ids) {
    $m = Get-Tmdb "movie/${id}?language=zh-TW&append_to_response=release_dates"
    if (-not $m.runtime -or -not $m.poster_path) { continue }   # 缺片長或海報的略過

    $tw = ($m.release_dates.results | Where-Object { $_.iso_3166_1 -eq 'TW' }).release_dates
    $theatrical = $tw | Where-Object { $_.type -in 2, 3 } | Sort-Object release_date -Descending | Select-Object -First 1
    $date = if ($theatrical) { ([string]$theatrical.release_date).Substring(0, 10) } else { $m.release_date }
    if (-not $date) { continue }

    $cert = "$(($tw | Where-Object { $_.certification } | Select-Object -First 1).certification)"
    $rating = $ratingMap[$cert]
    if (-not $rating) { $rating = '保護級'; Write-Warning "$($m.title)：TMDB 沒有分級，暫填保護級" }

    [pscustomobject]@{
        Title = $m.title; Rating = $rating; Description = "$($m.overview)"; Duration = $m.runtime
        ReleaseDate = [datetime]$date; Poster = "https://image.tmdb.org/t/p/w500$($m.poster_path)"
        Genres = @($m.genres | ForEach-Object { $genreMap[[int]$_.id] } | Where-Object { $_ } | Select-Object -Unique)
    }
}

if (-not ($movies | Where-Object { $_.ReleaseDate -le $today })) { throw 'TMDB 沒有回傳可用的上映中電影，資料庫未修改。' }

$connection = New-Object System.Data.SqlClient.SqlConnection(
    "Server=$Server;Database=MovieBookingSystem_New;Integrated Security=True")
$connection.Open()
$transaction = $connection.BeginTransaction()

function Invoke-Sql($sql, $values = @{}) {
    $command = $connection.CreateCommand()
    $command.Transaction = $transaction
    $command.CommandText = $sql
    $command.CommandTimeout = 300
    foreach ($key in $values.Keys) { [void]$command.Parameters.AddWithValue("@$key", $values[$key]) }
    [void]$command.ExecuteNonQuery()
}

try {
    foreach ($m in $movies) {
        $values = @{ Title = $m.Title; Rating = $m.Rating; Description = $m.Description
                     Duration = $m.Duration; ReleaseDate = $m.ReleaseDate; Poster = $m.Poster }
        Invoke-Sql @'
UPDATE Movie SET Rating=@Rating, Description=@Description, Duration=@Duration,
    ReleaseDate=@ReleaseDate, PosterURL=@Poster, IsPublished=1 WHERE Title=@Title;
IF @@ROWCOUNT = 0
    INSERT INTO Movie (Title, Rating, Description, Duration, ReleaseDate, PosterURL, IsPublished)
    VALUES (@Title, @Rating, @Description, @Duration, @ReleaseDate, @Poster, 1);
'@ $values

        foreach ($genre in $m.Genres) {
            Invoke-Sql @'
INSERT INTO MovieGenre (MovieID, GenreID)
SELECT m.MovieID, g.GenreID FROM Movie m CROSS JOIN Genre g
WHERE m.Title=@Title AND g.GenreName=@Genre
  AND NOT EXISTS (SELECT 1 FROM MovieGenre x WHERE x.MovieID=m.MovieID AND x.GenreID=g.GenreID);
'@ @{ Title = $m.Title; Genre = $genre }
        }
    }

    # 下架範例電影，刪除未來沒有訂單的場次後重新排片
    Invoke-Sql @'
UPDATE Movie SET IsPublished = 0
WHERE Title IN (N'測試電影', N'星海救援', N'毛毛大冒險', N'午夜房客', N'笑鬧辦公室', N'龍之谷傳說', N'雨後的約定');

DECLARE @Old TABLE (SessionID INT PRIMARY KEY);
INSERT INTO @Old
SELECT SessionID FROM MovieSession ms
WHERE ms.StartTime > SYSDATETIME()
  AND NOT EXISTS (SELECT 1 FROM Booking b WHERE b.SessionID = ms.SessionID);

DELETE FROM SessionSeat WHERE SessionID IN (SELECT SessionID FROM @Old);
DELETE FROM MovieSession WHERE SessionID IN (SELECT SessionID FROM @Old);

EXEC usp_GenerateSessions @Days = 14;
'@

    $transaction.Commit()
}
catch {
    if ($transaction.Connection) { $transaction.Rollback() }
    throw
}
finally {
    $connection.Close()
}

"已匯入 $(@($movies).Count) 部電影："
$movies | Sort-Object ReleaseDate | ForEach-Object { "  {0:yyyy-MM-dd}  {1}（{2}）" -f $_.ReleaseDate, $_.Title, $_.Rating }
