using System.Data;
using Microsoft.AspNetCore.Mvc;
using Microsoft.Data.SqlClient;
using MovieBookingWeb.Models;

namespace MovieBookingWeb.Controllers
{
    // 首頁、購票、付款流程
    public partial class MovieController
    {
        // 付款方式一律為臨櫃付款（取票時在影城櫃台付款）
        private const string CounterPayment = "Counter";

        private SqlConnection OpenConnection()
        {
            var connection = new SqlConnection(
                _configuration.GetConnectionString("DefaultConnection"));
            connection.Open();
            return connection;
        }

        private record AgeCheckResult(string? Error, bool MissingBirthDate, int MovieID);

        // 限制級電影只能由年滿 18 歲的會員訂購（沒有生日資料也不行）
        private static AgeCheckResult CheckAgeLimit(
            SqlConnection connection, SqlTransaction? transaction, int memberID, int sessionID)
        {
            using var command = new SqlCommand(@"
                SELECT m.MovieID, m.Rating, mem.BirthDate
                FROM MovieSession ms
                INNER JOIN Movie m ON m.MovieID = ms.MovieID
                INNER JOIN Member mem ON mem.MemberID = @MemberID
                WHERE ms.SessionID = @SessionID;", connection, transaction);
            command.Parameters.AddWithValue("@MemberID", memberID);
            command.Parameters.AddWithValue("@SessionID", sessionID);

            using var reader = command.ExecuteReader();

            // 找不到場次時交給後面的流程處理
            if (!reader.Read() || reader.GetString(1) != "限制級")
            {
                return new AgeCheckResult(null, false, 0);
            }

            int movieID = reader.GetInt32(0);

            if (reader.IsDBNull(2))
            {
                return new AgeCheckResult(
                    "這是限制級電影，需年滿 18 歲才能購票。請先填寫生日。", true, movieID);
            }

            if (reader.GetDateTime(2) > DateTime.Today.AddYears(-18))
            {
                return new AgeCheckResult("未滿 18 歲不可購買限制級電影。", false, movieID);
            }

            return new AgeCheckResult(null, false, movieID);
        }

        // 年齡檢查沒通過：沒填生日的請他去會員資料，未成年的回到購票頁
        private IActionResult AgeDenied(AgeCheckResult result)
        {
            TempData["AgeError"] = result.Error;

            return result.MissingBirthDate
                ? RedirectToAction("Profile", "Account")
                : RedirectToAction("Book", new { id = result.MovieID });
        }

        // 首頁：現正熱映／即將上映，以及電影搜尋
        public IActionResult Index(string? tab, string? q)
        {
            tab = tab == "soon" ? tab : "now";
            q = string.IsNullOrWhiteSpace(q) ? null : q.Trim();

            using var connection = OpenConnection();

            // 有搜尋字串時搜尋全部上架電影，否則依分頁篩選
            var movies = QueryMovies(connection, @"
                IsPublished = 1
                AND (
                    (@Keyword IS NOT NULL AND CHARINDEX(@Keyword, Title) > 0)
                    OR (@Keyword IS NULL AND @Tab = 'now'
                        AND ReleaseDate <= CAST(GETDATE() AS DATE))
                    OR (@Keyword IS NULL AND @Tab = 'soon'
                        AND ReleaseDate > CAST(GETDATE() AS DATE))
                )",
                new SqlParameter("@Keyword", SqlDbType.NVarChar, 100)
                    { Value = (object?)q ?? DBNull.Value },
                new SqlParameter("@Tab", tab));

            ViewBag.Tab = tab;
            ViewBag.Keyword = q;

            return View(movies);
        }

        private static List<Movie> QueryMovies(
            SqlConnection connection, string where, params SqlParameter[] parameters)
        {
            var movies = new List<Movie>();

            using var command = new SqlCommand($@"
                SELECT MovieID, Title, Rating, Duration, ReleaseDate, PosterURL
                FROM Movie
                WHERE {where}
                ORDER BY ReleaseDate DESC;", connection);
            command.Parameters.AddRange(parameters);

            using var reader = command.ExecuteReader();

            while (reader.Read())
            {
                movies.Add(new Movie
                {
                    MovieID = Convert.ToInt32(reader["MovieID"]),
                    Title = reader["Title"].ToString()!,
                    Rating = reader["Rating"].ToString()!,
                    Duration = Convert.ToInt32(reader["Duration"]),
                    ReleaseDate = Convert.ToDateTime(reader["ReleaseDate"]),
                    PosterURL = reader["PosterURL"].ToString()!
                });
            }

            return movies;
        }

        // 購票畫面；沒有指定電影時（快速訂票）先選電影
        public IActionResult Book(int? id, int? sessionID)
        {
            var model = new BookViewModel { SelectedSessionID = sessionID };

            using (var connection = OpenConnection())
            {
                model.Movies = QueryMovies(connection, "IsPublished = 1");
            }

            model.Movie = model.Movies.FirstOrDefault(m => m.MovieID == id);

            if (id != null && model.Movie == null)
            {
                return NotFound();
            }

            if (model.Movie != null)
            {
                // 只列出尚未開演的場次
                model.Sessions = GetMovieSessions(model.Movie.MovieID)
                    .Where(s => s.StartTime > DateTime.Now)
                    .ToList();
            }

            return View(model);
        }

        // 付款畫面
        public IActionResult Checkout(int sessionID, List<int> seatIDs)
        {
            int? memberID = HttpContext.Session.GetInt32("MemberID");

            if (memberID == null)
            {
                return RedirectToAction("Login", "Account",
                    new { returnUrl = Request.Path + Request.QueryString });
            }

            var model = new CheckoutViewModel();

            using var connection = OpenConnection();

            var ageCheck = CheckAgeLimit(connection, null, memberID.Value, sessionID);

            if (ageCheck.Error != null)
            {
                return AgeDenied(ageCheck);
            }

            using (var command = new SqlCommand(@"
                SELECT m.Title, ms.StartTime, ms.TicketBasePrice,
                       c.CinemaName, t.TheaterName
                FROM MovieSession ms
                INNER JOIN Movie m ON m.MovieID = ms.MovieID
                INNER JOIN Theater t ON t.TheaterID = ms.TheaterID
                INNER JOIN Cinema c ON c.CinemaID = t.CinemaID
                WHERE ms.SessionID = @SessionID
                  AND ms.IsActive = 1
                  AND ms.StartTime > SYSDATETIME();", connection))
            {
                command.Parameters.AddWithValue("@SessionID", sessionID);
                using var reader = command.ExecuteReader();

                if (!reader.Read())
                {
                    return NotFound();
                }

                model.MovieTitle = reader.GetString(0);
                model.Session = new MovieSession
                {
                    SessionID = sessionID,
                    StartTime = reader.GetDateTime(1),
                    TicketBasePrice = reader.GetDecimal(2),
                    CinemaName = reader.GetString(3),
                    TheaterName = reader.GetString(4)
                };
            }

            using (var command = new SqlCommand(@"
                SELECT s.SeatID, s.RowLabel, s.SeatNumber
                FROM SessionSeat ss
                INNER JOIN Seat s ON s.SeatID = ss.SeatID
                WHERE ss.SessionID = @SessionID
                  AND ss.Status = 'Available'
                ORDER BY s.RowLabel, s.SeatNumber;", connection))
            {
                command.Parameters.AddWithValue("@SessionID", sessionID);
                using var reader = command.ExecuteReader();

                while (reader.Read())
                {
                    if (seatIDs.Contains(reader.GetInt32(0)))
                    {
                        model.Seats.Add(new SeatSelectionItem
                        {
                            SeatID = reader.GetInt32(0),
                            RowLabel = reader.GetString(1),
                            SeatNumber = reader.GetInt32(2),
                            Status = "Available"
                        });
                    }
                }
            }

            // 座位沒選、超過六個、或已被別人買走，回選位頁
            if (model.Seats.Count == 0 || model.Seats.Count > 6
                || model.Seats.Count != seatIDs.Count)
            {
                TempData["SeatError"] = "座位資料不正確或已售出，請重新選擇。";
                return RedirectToAction("SeatSelection",
                    new { id = sessionID, count = Math.Clamp(seatIDs.Count, 1, 6) });
            }

            using (var command = new SqlCommand(@"
                SELECT TicketTypeID, TypeName, DiscountRate
                FROM TicketType
                WHERE IsActive = 1
                ORDER BY TicketTypeID;", connection))
            using (var reader = command.ExecuteReader())
            {
                while (reader.Read())
                {
                    model.TicketTypes.Add(new TicketType
                    {
                        TicketTypeID = reader.GetInt32(0),
                        TypeName = reader.GetString(1),
                        DiscountRate = reader.GetDecimal(2)
                    });
                }
            }

            return View(model);
        }

        // 建立訂單（臨櫃付款），全部在同一個交易內
        [HttpPost]
        [ValidateAntiForgeryToken]
        public IActionResult CreateBooking(BookingRequest request, string returnUrl)
        {
            int? memberID = HttpContext.Session.GetInt32("MemberID");

            if (memberID == null)
            {
                return RedirectToAction("Login", "Account");
            }

            IActionResult Fail(string message)
            {
                TempData["PayError"] = message;
                return Url.IsLocalUrl(returnUrl)
                    ? LocalRedirect(returnUrl)
                    : RedirectToAction("Index");
            }

            if (request.SeatIDs.Count is < 1 or > 6
                || request.SeatIDs.Distinct().Count() != request.SeatIDs.Count
                || request.TicketTypeIDs.Count != request.SeatIDs.Count)
            {
                return Fail("請選擇 1 到 6 個座位。");
            }

            string bookingCode =
                "BK" + DateTime.Now.ToString("yyyyMMddHHmmss")
                + Guid.NewGuid().ToString("N").Substring(0, 6);

            using var connection = OpenConnection();
            using var transaction = connection.BeginTransaction();

            try
            {
                int bookingID;

                var ageCheck = CheckAgeLimit(
                    connection, transaction, memberID.Value, request.SessionID);

                if (ageCheck.Error != null)
                {
                    transaction.Rollback();
                    return Fail(ageCheck.Error);
                }

                // 只有尚未開演且啟用中的場次可以建立訂單
                using (var command = new SqlCommand(@"
                    INSERT INTO Booking (MemberID, SessionID, BookingCode, PaymentMethod)
                    OUTPUT INSERTED.BookingID
                    SELECT @MemberID, SessionID, @BookingCode, @PaymentMethod
                    FROM MovieSession
                    WHERE SessionID = @SessionID
                      AND IsActive = 1
                      AND StartTime > SYSDATETIME();", connection, transaction))
                {
                    command.Parameters.AddWithValue("@MemberID", memberID.Value);
                    command.Parameters.AddWithValue("@SessionID", request.SessionID);
                    command.Parameters.AddWithValue("@BookingCode", bookingCode);
                    command.Parameters.AddWithValue("@PaymentMethod", CounterPayment);

                    object? result = command.ExecuteScalar();

                    if (result == null)
                    {
                        transaction.Rollback();
                        return Fail("此場次已開演或停止售票。");
                    }

                    bookingID = Convert.ToInt32(result);
                }

                // 預存程序一次只收一種票種，所以依票種分組、在同一個交易內分批呼叫
                foreach (var group in request.SeatIDs
                    .Zip(request.TicketTypeIDs, (seat, type) => (seat, type))
                    .GroupBy(x => x.type))
                {
                    var seatTable = new DataTable();
                    seatTable.Columns.Add("SeatID", typeof(int));

                    foreach (var item in group)
                    {
                        seatTable.Rows.Add(item.seat);
                    }

                    using var command = new SqlCommand(
                        "dbo.usp_AddBookingSeats", connection, transaction);
                    command.CommandType = CommandType.StoredProcedure;
                    command.Parameters.AddWithValue("@BookingID", bookingID);
                    command.Parameters.AddWithValue("@MemberID", memberID.Value);
                    command.Parameters.AddWithValue("@SessionID", request.SessionID);
                    command.Parameters.AddWithValue("@TicketTypeID", group.Key);

                    var seats = command.Parameters.AddWithValue("@SeatIDs", seatTable);
                    seats.SqlDbType = SqlDbType.Structured;
                    seats.TypeName = "dbo.SeatIDList";

                    command.ExecuteNonQuery();
                }

                transaction.Commit();

                return RedirectToAction("BookingSuccess", new { id = bookingID });
            }
            catch (SqlException ex)
            {
                // Stored Procedure 失敗時可能已經回滾整個交易
                if (transaction.Connection != null)
                {
                    transaction.Rollback();
                }

                return Fail("訂票失敗：" + ex.Message);
            }
        }
    }
}
