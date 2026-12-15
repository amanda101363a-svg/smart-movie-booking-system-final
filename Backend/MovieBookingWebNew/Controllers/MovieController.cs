
using System.Data;
using Microsoft.AspNetCore.Mvc;
using Microsoft.Data.SqlClient;
using MovieBookingWeb.Models;

namespace MovieBookingWeb.Controllers
{
    public partial class MovieController : Controller
    {
        private readonly IConfiguration _configuration;

        // 檢查目前登入者是否為管理員
        // 檢查目前登入者是否為管理員
        private bool IsAdmin()
        {
            // 取得目前登入會員 ID
            int? memberID = HttpContext.Session.GetInt32("MemberID");

            // 尚未登入，直接拒絕
            if (memberID == null)
            {
                return false;
            }

            string connectionString =
                _configuration.GetConnectionString("DefaultConnection")!;

            using (SqlConnection connection =
                new SqlConnection(connectionString))
            {
                connection.Open();

                string sql = @"
                    SELECT Role
                    FROM Member
                    WHERE MemberID = @MemberID;
                ";

                using (SqlCommand command =
                    new SqlCommand(sql, connection))
                {
                    command.Parameters.AddWithValue(
                        "@MemberID", memberID.Value);

                    string? role = command.ExecuteScalar()?.ToString();

                    // 同步更新 Session 中的角色
                    HttpContext.Session.SetString(
                        "MemberRole", role ?? "");

                    return role == "Admin";
                }
            }
        }

        public MovieController(IConfiguration configuration)
        {
            _configuration = configuration;
        }

        
        // 顯示單部電影詳細資訊及放映場次
        public IActionResult Details(int id)
        {
            Movie? movie = null;

            string connectionString =
                _configuration.GetConnectionString("DefaultConnection")!;

            using (SqlConnection connection = new SqlConnection(connectionString))
            {
                connection.Open();

                string sql = @"
                    SELECT
                        MovieID, Title, Rating, Description,
                        Duration, ReleaseDate, PosterURL,
                        IsPublished, CreatedAt
                    FROM Movie
                    WHERE MovieID = @MovieID
                      AND IsPublished = 1;
                ";

                using (SqlCommand command = new SqlCommand(sql, connection))
                {
                    command.Parameters.AddWithValue("@MovieID", id);

                    using (SqlDataReader reader = command.ExecuteReader())
                    {
                        if (reader.Read())
                        {
                            movie = new Movie
                            {
                                MovieID = Convert.ToInt32(reader["MovieID"]),
                                Title = reader["Title"].ToString()!,
                                Rating = reader["Rating"].ToString()!,
                                Description = reader["Description"].ToString()!,
                                Duration = Convert.ToInt32(reader["Duration"]),
                                ReleaseDate = Convert.ToDateTime(reader["ReleaseDate"]),
                                PosterURL = reader["PosterURL"].ToString()!,
                                IsPublished = Convert.ToBoolean(reader["IsPublished"]),
                                CreatedAt = Convert.ToDateTime(reader["CreatedAt"])
                            };
                        }
                    }
                }
            }

            if (movie == null)
            {
                return NotFound();
            }

            // 查詢這部電影的放映場次
            List<MovieSession> sessions = GetMovieSessions(id);

            // 將電影和場次包裝在同一個 ViewModel
            MovieDetailsViewModel viewModel = new MovieDetailsViewModel
            {
                Movie = movie,
                MovieSessions = sessions
            };

            return View(viewModel);
        }


        // 查詢指定電影的放映場次
        private List<MovieSession> GetMovieSessions(int movieID)
        {
            List<MovieSession> sessions = new List<MovieSession>();

            string connectionString =
                _configuration.GetConnectionString("DefaultConnection")!;

            using (SqlConnection connection = new SqlConnection(connectionString))
            {
                connection.Open();

                string sql = @"
                    SELECT
                        ms.SessionID,
                        ms.MovieID,
                        ms.TheaterID,
                        ms.StartTime,
                        ms.TicketBasePrice,
                        c.CinemaName,
                        c.Address AS CinemaAddress,
                        t.TheaterName,
                        c.Region,
                        t.HallType
                    FROM MovieSession ms
                    INNER JOIN Theater t
                        ON ms.TheaterID = t.TheaterID
                    INNER JOIN Cinema c
                        ON t.CinemaID = c.CinemaID
                    WHERE ms.MovieID = @MovieID
                      AND ms.IsActive = 1
                      AND c.IsActive = 1
                    ORDER BY ms.StartTime;
                ";

                using (SqlCommand command = new SqlCommand(sql, connection))
                {
                    command.Parameters.AddWithValue("@MovieID", movieID);

                    using (SqlDataReader reader = command.ExecuteReader())
                    {
                        while (reader.Read())
                        {
                            MovieSession session = new MovieSession
                            {
                                SessionID = Convert.ToInt32(reader["SessionID"]),
                                MovieID = Convert.ToInt32(reader["MovieID"]),
                                TheaterID = Convert.ToInt32(reader["TheaterID"]),
                                StartTime = Convert.ToDateTime(reader["StartTime"]),
                                TicketBasePrice = Convert.ToDecimal(reader["TicketBasePrice"]),
                                CinemaName = reader["CinemaName"].ToString()!,
                                CinemaAddress = reader["CinemaAddress"].ToString()!,
                                TheaterName = reader["TheaterName"].ToString()!,
                                Region = reader["Region"].ToString()!,
                                HallType = reader["HallType"].ToString()!
                            };

                            sessions.Add(session);
                        }
                    }
                }
            }

            return sessions;
        }


    


        // 顯示指定場次的座位選擇頁面
        public IActionResult SeatSelection(int id)
        {
            SeatSelectionViewModel viewModel = new SeatSelectionViewModel();

            // 已登入的會員先檢查限制級電影的年齡（未登入者在付款前會被要求登入）
            int? loginMemberID = HttpContext.Session.GetInt32("MemberID");

            if (loginMemberID != null)
            {
                using var ageConnection = OpenConnection();
                var ageCheck = CheckAgeLimit(ageConnection, null, loginMemberID.Value, id);

                if (ageCheck.Error != null)
                {
                    return AgeDenied(ageCheck);
                }
            }

            string connectionString =
                _configuration.GetConnectionString("DefaultConnection")!;

            using (SqlConnection connection = new SqlConnection(connectionString))
            {
                connection.Open();

                // 先查詢場次、影城及影廳資訊
                string sessionSql = @"
                    SELECT
                        ms.SessionID,
                        ms.MovieID,
                        ms.TheaterID,
                        ms.StartTime,
                        ms.TicketBasePrice,
                        c.CinemaName,
                        c.Address AS CinemaAddress,
                        t.TheaterName,
                        c.Region,
                        t.HallType
                    FROM MovieSession ms
                    INNER JOIN Theater t
                        ON ms.TheaterID = t.TheaterID
                    INNER JOIN Cinema c
                        ON t.CinemaID = c.CinemaID
                    WHERE ms.SessionID = @SessionID
                      AND ms.IsActive = 1
                      AND c.IsActive = 1;
                ";

                using (SqlCommand command = new SqlCommand(sessionSql, connection))
                {
                    command.Parameters.AddWithValue("@SessionID", id);

                    using (SqlDataReader reader = command.ExecuteReader())
                    {
                        if (!reader.Read())
                        {
                            return NotFound();
                        }

                        viewModel.Session = new MovieSession
                        {
                            SessionID = Convert.ToInt32(reader["SessionID"]),
                            MovieID = Convert.ToInt32(reader["MovieID"]),
                            TheaterID = Convert.ToInt32(reader["TheaterID"]),
                            StartTime = Convert.ToDateTime(reader["StartTime"]),
                            TicketBasePrice = Convert.ToDecimal(reader["TicketBasePrice"]),
                            CinemaName = reader["CinemaName"].ToString()!,
                            CinemaAddress = reader["CinemaAddress"].ToString()!,
                            TheaterName = reader["TheaterName"].ToString()!,
                            HallType = reader["HallType"].ToString()!
                        };
                    }
                }

                // 再查詢這個場次的所有座位及目前狀態
                string seatSql = @"
                    SELECT
                        s.SeatID,
                        s.RowLabel,
                        s.SeatNumber,
                        ss.Status,
                        s.SeatType,
                        s.AisleAfter
                    FROM Seat s
                    INNER JOIN SessionSeat ss
                        ON s.SeatID = ss.SeatID
                    WHERE ss.SessionID = @SessionID
                    ORDER BY s.RowLabel, s.SeatNumber;
                ";

                using (SqlCommand command = new SqlCommand(seatSql, connection))
                {
                    command.Parameters.AddWithValue("@SessionID", id);

                    using (SqlDataReader reader = command.ExecuteReader())
                    {
                        while (reader.Read())
                        {
                            SeatSelectionItem seat = new SeatSelectionItem
                            {
                                SeatID = Convert.ToInt32(reader["SeatID"]),
                                RowLabel = reader["RowLabel"].ToString()!,
                                SeatNumber = Convert.ToInt32(reader["SeatNumber"]),
                                Status = reader["Status"].ToString()!,
                                SeatType = reader["SeatType"].ToString()!,
                                AisleAfter = Convert.ToBoolean(reader["AisleAfter"])
                            };

                            viewModel.Seats.Add(seat);
                        }
                    }
                }

                // 最後查詢所有啟用中的票種
                string ticketTypeSql = @"
                    SELECT
                        TicketTypeID,
                        TypeName,
                        DiscountRate
                    FROM TicketType
                    WHERE IsActive = 1;
                ";

                using (SqlCommand command = new SqlCommand(ticketTypeSql, connection))
                {
                    using (SqlDataReader reader = command.ExecuteReader())
                    {
                        while (reader.Read())
                        {
                            TicketType ticketType = new TicketType
                            {
                                TicketTypeID = Convert.ToInt32(reader["TicketTypeID"]),
                                TypeName = reader["TypeName"].ToString()!,
                                DiscountRate = Convert.ToDecimal(reader["DiscountRate"])
                            };

                            viewModel.TicketTypes.Add(ticketType);
                        }
                    }
                }
            }

            return View(viewModel);
        }

       
       

        // 顯示訂票成功頁面
        public IActionResult BookingSuccess(int id)
        {
            BookingSuccessViewModel viewModel =
                new BookingSuccessViewModel();

            // 取得目前登入會員 ID
            int? memberID = HttpContext.Session.GetInt32("MemberID");

            // 尚未登入就不能查看訂單
            if (memberID == null)
            {
                return RedirectToAction("Login", "Account");
            }

            string connectionString =
                _configuration.GetConnectionString("DefaultConnection")!;

            using (SqlConnection connection =
                new SqlConnection(connectionString))
            {
                connection.Open();

                // 1. 查詢訂單、電影、影城及場次資訊
               string bookingSql = @"
                    SELECT
                        b.BookingID,
                        b.BookingCode,
                        b.Status,
                        b.TotalAmount,
                        b.PaymentMethod,
                        m.Title AS MovieTitle,
                        c.CinemaName,
                        c.Address AS CinemaAddress,
                        t.TheaterName,
                        ms.StartTime
                    FROM Booking b
                    INNER JOIN MovieSession ms ON b.SessionID = ms.SessionID
                    INNER JOIN Movie m ON ms.MovieID = m.MovieID
                    INNER JOIN Theater t ON ms.TheaterID = t.TheaterID
                    INNER JOIN Cinema c ON t.CinemaID = c.CinemaID
                    WHERE b.BookingID = @BookingID
                    AND b.MemberID = @MemberID;
                ";

                using (SqlCommand command =
                    new SqlCommand(bookingSql, connection))
                {
                    command.Parameters.AddWithValue("@BookingID", id);
                    command.Parameters.AddWithValue("@MemberID", memberID.Value);

                    using (SqlDataReader reader = command.ExecuteReader())
                    {
                        if (!reader.Read())
                        {
                            return NotFound();
                        }

                        viewModel.BookingID =
                            Convert.ToInt32(reader["BookingID"]);

                        viewModel.BookingCode =
                            reader["BookingCode"].ToString()!;

                            viewModel.Status =
                        reader["Status"].ToString()!;

                        viewModel.TotalAmount =
                            Convert.ToDecimal(reader["TotalAmount"]);

                        viewModel.PaymentMethod =
                            reader["PaymentMethod"].ToString()!;

                        viewModel.MovieTitle =
                            reader["MovieTitle"].ToString()!;

                        viewModel.CinemaName =
                            reader["CinemaName"].ToString()!;

                        viewModel.CinemaAddress =
                            reader["CinemaAddress"].ToString()!;

                        viewModel.TheaterName =
                            reader["TheaterName"].ToString()!;

                        viewModel.StartTime =
                            Convert.ToDateTime(reader["StartTime"]);
                    }
                }

                // 2. 查詢這筆訂單的所有有效票券
                string ticketSql = @"
                    SELECT
                        bs.BookingSeatID,
                        bs.TicketStatus,
                        s.RowLabel,
                        s.SeatNumber,
                        tt.TypeName,
                        bs.Price
                    FROM BookingSeat bs
                    INNER JOIN SessionSeat ss
                        ON bs.SessionSeatID = ss.SessionSeatID
                    INNER JOIN Seat s
                        ON ss.SeatID = s.SeatID
                    INNER JOIN TicketType tt
                        ON bs.TicketTypeID = tt.TicketTypeID
                    WHERE bs.BookingID = @BookingID
                    AND EXISTS
                    (
                        SELECT 1
                        FROM Booking b
                        WHERE b.BookingID = bs.BookingID
                            AND b.MemberID = @MemberID
                    )
                    ORDER BY s.RowLabel, s.SeatNumber;
                ";

                using (SqlCommand command =
                    new SqlCommand(ticketSql, connection))
                {
                    command.Parameters.AddWithValue("@BookingID", id);
                    command.Parameters.AddWithValue("@MemberID", memberID.Value);

                    using (SqlDataReader reader = command.ExecuteReader())
                    {
                        while (reader.Read())
                        {
                            BookingTicketItem ticket =
                                new BookingTicketItem
                                {
                                    BookingSeatID =
                                        Convert.ToInt32(reader["BookingSeatID"]),
                                    
                                    TicketStatus = 
                                        reader["TicketStatus"].ToString()!,
                                    
                                    RowLabel =
                                        reader["RowLabel"].ToString()!,

                                    SeatNumber =
                                        Convert.ToInt32(reader["SeatNumber"]),

                                    TicketTypeName =
                                        reader["TypeName"].ToString()!,

                                    Price =
                                        Convert.ToDecimal(reader["Price"])
                                };

                            viewModel.Tickets.Add(ticket);
                        }
                    }
                }
            }

            return View(viewModel);
        }

        // 取消指定票券
        [HttpPost]
        [ValidateAntiForgeryToken]
        public IActionResult CancelBookingSeat(int bookingID, int bookingSeatID)
        {
            // 取得目前登入會員的 ID
            int? sessionMemberID = HttpContext.Session.GetInt32("MemberID");

            // 如果尚未登入，導向登入頁面
            if (sessionMemberID == null)
            {
                return RedirectToAction("Login", "Account");
            }

            int memberID = sessionMemberID.Value;

            string connectionString =
                _configuration.GetConnectionString("DefaultConnection")!;

            try
            {
                using (SqlConnection connection =
                    new SqlConnection(connectionString))
                {
                    connection.Open();

                    using (SqlCommand command =
                        new SqlCommand("dbo.usp_CancelBookingSeat", connection))
                    {
                        command.CommandType = CommandType.StoredProcedure;

                        command.Parameters.AddWithValue("@BookingID", bookingID);
                        command.Parameters.AddWithValue("@MemberID", memberID);
                        command.Parameters.AddWithValue("@BookingSeatID", bookingSeatID);

                        command.ExecuteNonQuery();
                    }
                }

                // 取消成功才顯示綠色訊息
                TempData["CancelSuccess"] = "票券取消成功！訂單金額已更新。";

                return RedirectToAction("BookingSuccess", new { id = bookingID });
            }
            catch (Exception ex)
            {
                // 取消失敗才顯示紅色訊息
                TempData["CancelError"] = ex.Message;

                return RedirectToAction("BookingSuccess", new { id = bookingID });
            }
        }
        
        // 顯示我的訂單
        public IActionResult MyBookings()
        {
            List<BookingListItem> bookings = new List<BookingListItem>();

            // 取得目前登入會員的 ID
            int? sessionMemberID = HttpContext.Session.GetInt32("MemberID");

            // 如果尚未登入，導向登入頁面
            if (sessionMemberID == null)
            {
                return RedirectToAction("Login", "Account");
            }

            int memberID = sessionMemberID.Value;

            string connectionString =
                _configuration.GetConnectionString("DefaultConnection")!;

            using (SqlConnection connection = new SqlConnection(connectionString))
            {
                connection.Open();

                string sql = @"
                    SELECT
                        b.BookingID,
                        b.BookingCode,
                        m.Title AS MovieTitle,
                        c.CinemaName,
                        t.TheaterName,
                        ms.StartTime,
                        b.BookingDate,
                        b.TotalAmount,
                        b.Status
                    FROM Booking b
                    INNER JOIN MovieSession ms ON b.SessionID = ms.SessionID
                    INNER JOIN Movie m ON ms.MovieID = m.MovieID
                    INNER JOIN Theater t ON ms.TheaterID = t.TheaterID
                    INNER JOIN Cinema c ON t.CinemaID = c.CinemaID
                    WHERE b.MemberID = @MemberID
                    AND EXISTS (
                        SELECT 1
                        FROM BookingSeat bs
                        WHERE bs.BookingID = b.BookingID
                    )
                    ORDER BY b.BookingDate DESC;";

                using (SqlCommand command = new SqlCommand(sql, connection))
                {
                    command.Parameters.Add("@MemberID", SqlDbType.Int).Value = memberID;

                    using (SqlDataReader reader = command.ExecuteReader())
                    {
                        while (reader.Read())
                        {
                            BookingListItem booking = new BookingListItem
                            {
                                BookingID = Convert.ToInt32(reader["BookingID"]),
                                BookingCode = reader["BookingCode"].ToString()!,
                                MovieTitle = reader["MovieTitle"].ToString()!,
                                CinemaName = reader["CinemaName"].ToString()!,
                                TheaterName = reader["TheaterName"].ToString()!,
                                StartTime = Convert.ToDateTime(reader["StartTime"]),
                                BookingDate = Convert.ToDateTime(reader["BookingDate"]),
                                TotalAmount = Convert.ToDecimal(reader["TotalAmount"]),
                                Status = reader["Status"].ToString()!
                            };

                            bookings.Add(booking);
                        }
                    }
                }
            }

            return View(bookings);
        }

        // 電影管理頁面
        public IActionResult Manage()
        {
            // 確認是否為管理員
            if (!IsAdmin())
            {
                return RedirectToAction("Login", "Account");
            }

            List<Movie> movies = new List<Movie>();

            string connectionString =
                _configuration.GetConnectionString("DefaultConnection")!;

            using (SqlConnection connection = new SqlConnection(connectionString))
            {
                connection.Open();

                string sql = @"
                    SELECT MovieID, Title, Rating, Description,
                        Duration, ReleaseDate, PosterURL,
                        IsPublished, CreatedAt
                    FROM Movie
                    ORDER BY ReleaseDate DESC;";

                using (SqlCommand command = new SqlCommand(sql, connection))
                using (SqlDataReader reader = command.ExecuteReader())
                {
                    while (reader.Read())
                    {
                        Movie movie = new Movie
                        {
                            MovieID = Convert.ToInt32(reader["MovieID"]),
                            Title = reader["Title"].ToString()!,
                            Rating = reader["Rating"].ToString()!,
                            Description = reader["Description"].ToString()!,
                            Duration = Convert.ToInt32(reader["Duration"]),
                            ReleaseDate = Convert.ToDateTime(reader["ReleaseDate"]),
                            PosterURL = reader["PosterURL"].ToString()!,
                            IsPublished = Convert.ToBoolean(reader["IsPublished"]),
                            CreatedAt = Convert.ToDateTime(reader["CreatedAt"])
                        };

                        movies.Add(movie);
                    }
                }
            }

            return View(movies);
        }

        // 會員管理頁面
        public IActionResult Members()
        {
            if (!IsAdmin())
            {
                return RedirectToAction("Login", "Account");
            }

            List<MemberManagementViewModel> members =
                new List<MemberManagementViewModel>();

            string connectionString =
                _configuration.GetConnectionString("DefaultConnection")!;

            using (SqlConnection connection = new SqlConnection(connectionString))
            {
                connection.Open();

                string sql = @"
                    SELECT MemberID, Name, Phone, Email, Role, CreatedAt
                    FROM Member
                    ORDER BY CreatedAt DESC;";

                using (SqlCommand command = new SqlCommand(sql, connection))
                using (SqlDataReader reader = command.ExecuteReader())
                {
                    while (reader.Read())
                    {
                        MemberManagementViewModel member =
                            new MemberManagementViewModel
                            {
                                MemberID = Convert.ToInt32(reader["MemberID"]),
                                Name = reader["Name"].ToString()!,
                                Phone = reader["Phone"].ToString()!,
                                Email = reader["Email"].ToString()!,
                                Role = reader["Role"].ToString()!,
                                CreatedAt = Convert.ToDateTime(reader["CreatedAt"])
                            };

                        members.Add(member);
                    }
                }
            }

            return View(members);
        }

        [HttpPost]
        [ValidateAntiForgeryToken]
        public IActionResult ChangeMemberRole(int id, string role)
        {
            if (!IsAdmin())
            {
                return RedirectToAction("Login", "Account");
            }

            // 只允許 User 或 Admin
            if (role != "User" && role != "Admin")
            {
                return BadRequest();
            }

            // 取得目前登入的管理員 ID
            int? currentMemberID = HttpContext.Session.GetInt32("MemberID");

            if (currentMemberID == null)
            {
                return RedirectToAction("Login", "Account");
            }

            // 不允許管理員將自己的帳號降級
            if (currentMemberID.Value == id && role == "User")
            {
                TempData["MemberError"] = "不能將自己的管理員帳號降級！";
                return RedirectToAction("Members");
            }

            string connectionString =
                _configuration.GetConnectionString("DefaultConnection")!;

            using (SqlConnection connection = new SqlConnection(connectionString))
            {
                connection.Open();

                string sql = @"
                    BEGIN TRANSACTION;

                    -- 如果要將管理員降級，先確認目前管理員數量
                    IF @Role = 'User'
                    BEGIN
                        DECLARE @AdminCount INT;

                        SELECT @AdminCount = COUNT(*)
                        FROM Member WITH (UPDLOCK, HOLDLOCK)
                        WHERE Role = 'Admin';

                        -- 至少保留一位管理員
                        IF @AdminCount <= 1
                        BEGIN
                            ROLLBACK TRANSACTION;
                            THROW 50020, N'系統至少必須保留一位管理員。', 1;
                        END
                    END

                    -- 修改會員角色
                    UPDATE Member
                    SET Role = @Role
                    WHERE MemberID = @MemberID;

                    COMMIT TRANSACTION;
                ";

                using (SqlCommand command = new SqlCommand(sql, connection))
                {
                    command.Parameters.AddWithValue("@Role", role);
                    command.Parameters.AddWithValue("@MemberID", id);

                    try
                    {
                        int rows = command.ExecuteNonQuery();

                        if (rows == 0)
                        {
                            return NotFound();
                        }
                    }
                    catch (SqlException ex)
                    {
                        if (ex.Number == 50020)
                        {
                            TempData["MemberError"] = "系統至少必須保留一位管理員！";
                            return RedirectToAction("Members");
                        }

                        throw;
                    }
                }
            }

            TempData["MemberSuccess"] = "會員角色修改成功！";

            return RedirectToAction("Members");
        }

        // 管理員查詢所有會員訂單
        public IActionResult AdminBookings(string? keyword)
        {
            // 確認是否為管理員
            if (!IsAdmin())
            {
                return RedirectToAction("Login", "Account");
            }

            List<AdminBookingViewModel> bookings =
                new List<AdminBookingViewModel>();

            string connectionString =
                _configuration.GetConnectionString("DefaultConnection")!;

            using (SqlConnection connection =
                new SqlConnection(connectionString))
            {

                string sql = @"
                    SELECT
                        b.BookingID,
                        b.BookingCode,
                        b.MemberID,
                        m.Name AS MemberName,
                        m.Email AS MemberEmail,
                        mo.Title AS MovieTitle,
                        ms.StartTime,
                        b.TotalAmount,
                        b.Status,
                        b.BookingDate AS CreatedAt
                    FROM Booking b
                    INNER JOIN Member m
                        ON b.MemberID = m.MemberID
                    INNER JOIN MovieSession ms
                        ON b.SessionID = ms.SessionID
                    INNER JOIN Movie mo
                        ON ms.MovieID = mo.MovieID
                    WHERE
                        (@Keyword IS NULL
                        OR b.BookingCode LIKE @Keyword
                        OR m.Name LIKE @Keyword
                        OR m.Email LIKE @Keyword)
                    ORDER BY b.BookingDate DESC";

                using (SqlCommand command =
                    new SqlCommand(sql, connection))
                {
                    command.Parameters.AddWithValue(
                        "@Keyword",
                        string.IsNullOrWhiteSpace(keyword)
                            ? DBNull.Value
                            : $"%{keyword.Trim()}%"
                    );

                    connection.Open();

                    using (SqlDataReader reader = command.ExecuteReader())
                    {
                        while (reader.Read())
                        {
                            bookings.Add(new AdminBookingViewModel
                            {
                                BookingID = Convert.ToInt32(reader["BookingID"]),
                                BookingCode = reader["BookingCode"].ToString()!,
                                MemberID = Convert.ToInt32(reader["MemberID"]),
                                MemberName = reader["MemberName"].ToString()!,
                                MemberEmail = reader["MemberEmail"].ToString()!,
                                MovieTitle = reader["MovieTitle"].ToString()!,
                                StartTime = Convert.ToDateTime(reader["StartTime"]),
                                TotalAmount = Convert.ToDecimal(reader["TotalAmount"]),
                                Status = reader["Status"].ToString()!,
                                CreatedAt = Convert.ToDateTime(reader["CreatedAt"])
                            });
                        }
                    }
                }

            }
            ViewBag.Keyword = keyword;
            return View(bookings);
        }

        // 管理員查看單筆訂單詳細資料
        public IActionResult AdminBookingDetails(int id)
        {
            if (!IsAdmin())
            {
                return RedirectToAction("Login", "Account");
            }

            List<AdminBookingDetailViewModel> details =
                new List<AdminBookingDetailViewModel>();

            string connectionString =
                _configuration.GetConnectionString("DefaultConnection")!;

            using (SqlConnection connection =
                new SqlConnection(connectionString))
            {
                string sql = @"
                    SELECT
                        b.BookingID,
                        b.BookingCode,
                        m.Name AS MemberName,
                        m.Email AS MemberEmail,
                        mo.Title AS MovieTitle,
                        ms.StartTime,
                        bs.BookingSeatID,
                        bs.TicketNumber,
                        CONCAT(s.RowLabel, s.SeatNumber) AS SeatName,
                        tt.TypeName AS TicketTypeName,
                        bs.Price,
                        bs.TicketStatus
                    FROM Booking b
                    INNER JOIN Member m
                        ON b.MemberID = m.MemberID
                    INNER JOIN MovieSession ms
                        ON b.SessionID = ms.SessionID
                    INNER JOIN Movie mo
                        ON ms.MovieID = mo.MovieID
                    INNER JOIN BookingSeat bs
                        ON b.BookingID = bs.BookingID
                    INNER JOIN SessionSeat ss
                        ON bs.SessionSeatID = ss.SessionSeatID
                    INNER JOIN Seat s
                        ON ss.SeatID = s.SeatID
                    INNER JOIN TicketType tt
                        ON bs.TicketTypeID = tt.TicketTypeID
                    WHERE b.BookingID = @BookingID
                    ORDER BY s.RowLabel, s.SeatNumber;
                ";

                using (SqlCommand command =
                    new SqlCommand(sql, connection))
                {
                    command.Parameters.AddWithValue("@BookingID", id);

                    connection.Open();

                    using (SqlDataReader reader = command.ExecuteReader())
                    {
                        while (reader.Read())
                        {
                            details.Add(new AdminBookingDetailViewModel
                            {
                                BookingID = Convert.ToInt32(reader["BookingID"]),
                                BookingCode = reader["BookingCode"].ToString()!,
                                MemberName = reader["MemberName"].ToString()!,
                                MemberEmail = reader["MemberEmail"].ToString()!,
                                MovieTitle = reader["MovieTitle"].ToString()!,
                                StartTime = Convert.ToDateTime(reader["StartTime"]),
                                BookingSeatID = Convert.ToInt32(reader["BookingSeatID"]),
                                TicketNumber = reader["TicketNumber"].ToString()!,
                                SeatName = reader["SeatName"].ToString()!,
                                TicketTypeName = reader["TicketTypeName"].ToString()!,
                                Price = Convert.ToDecimal(reader["Price"]),
                                TicketStatus = reader["TicketStatus"].ToString()!
                            });
                        }
                    }
                }
            }

            if (details.Count == 0)
            {
                return NotFound();
            }

            return View(details);
        }


        // 預設只列出尚未開演的場次，showPast 為 true 時列出全部
        public IActionResult Sessions(bool showPast = false)
        {
            ViewBag.ShowPast = showPast;

            // 確認目前登入者是否為管理員
            if (!IsAdmin())
            {
                return RedirectToAction("Login", "Account");
            }

            string connectionString =
                _configuration.GetConnectionString("DefaultConnection")!;

            List<SessionManagementViewModel> sessions = new List<SessionManagementViewModel>();

            using (SqlConnection connection =
                new SqlConnection(connectionString))
            {
                connection.Open();

                string sql = @"
                    SELECT
                        ms.SessionID,
                        ms.MovieID,
                        m.Title AS MovieTitle,
                        ms.TheaterID,
                        t.TheaterName,
                        c.CinemaName,
                        ms.StartTime,
                        ms.TicketBasePrice,
                        ms.IsActive,
                        (SELECT COUNT(*) FROM Booking b
                         WHERE b.SessionID = ms.SessionID) AS BookingCount
                    FROM MovieSession ms
                    JOIN Movie m ON ms.MovieID = m.MovieID
                    JOIN Theater t ON ms.TheaterID = t.TheaterID
                    JOIN Cinema c ON t.CinemaID = c.CinemaID
                    WHERE @ShowPast = 1 OR ms.StartTime > SYSDATETIME()
                    ORDER BY ms.StartTime;
                ";

                using (SqlCommand command =
                    new SqlCommand(sql, connection))
                {
                    command.Parameters.AddWithValue("@ShowPast", showPast);

                    using (SqlDataReader reader = command.ExecuteReader())
                    {
                        while (reader.Read())
                        {
                            sessions.Add(new SessionManagementViewModel
                            {
                                SessionID = Convert.ToInt32(reader["SessionID"]),
                                MovieID = Convert.ToInt32(reader["MovieID"]),
                                MovieTitle = reader["MovieTitle"].ToString()!,
                                TheaterID = Convert.ToInt32(reader["TheaterID"]),
                                TheaterName = reader["TheaterName"].ToString()!,
                                CinemaName = reader["CinemaName"].ToString()!,
                                StartTime = Convert.ToDateTime(reader["StartTime"]),
                                TicketBasePrice = Convert.ToDecimal(reader["TicketBasePrice"]),
                                BookingCount = Convert.ToInt32(reader["BookingCount"]),
                                IsActive = Convert.ToBoolean(reader["IsActive"])
                            });
                        }
                    }
                }
            }

            return View(sessions);
        }

        [HttpGet]
        public IActionResult CreateSession()
        {
            // 確認目前登入者是否為管理員
            if (!IsAdmin())
            {
                return RedirectToAction("Login", "Account");
            }

            string connectionString =
                _configuration.GetConnectionString("DefaultConnection")!;

            using (SqlConnection connection =
                new SqlConnection(connectionString))
            {
                connection.Open();

                // 讀取已上架的電影
                string movieSql = @"
                    SELECT MovieID, Title
                    FROM Movie
                    WHERE IsPublished = 1
                    ORDER BY Title;
                ";

                List<object> movies = new List<object>();

                using (SqlCommand command =
                    new SqlCommand(movieSql, connection))
                using (SqlDataReader reader = command.ExecuteReader())
                {
                    while (reader.Read())
                    {
                        movies.Add(new
                        {
                            MovieID = Convert.ToInt32(reader["MovieID"]),
                            Title = reader["Title"].ToString()
                        });
                    }
                }

                // 讀取啟用中的影城
                string cinemaSql = @"
                    SELECT CinemaID, CinemaName
                    FROM Cinema
                    WHERE IsActive = 1
                    ORDER BY CinemaName;
                ";

                List<object> cinemas = new List<object>();

                using (SqlCommand command =
                    new SqlCommand(cinemaSql, connection))
                using (SqlDataReader reader = command.ExecuteReader())
                {
                    while (reader.Read())
                    {
                        cinemas.Add(new
                        {
                            CinemaID = Convert.ToInt32(reader["CinemaID"]),
                            CinemaName = reader["CinemaName"].ToString()
                        });
                    }
                }

                ViewBag.Movies = new Microsoft.AspNetCore.Mvc.Rendering.SelectList(
                    movies, "MovieID", "Title");

                ViewBag.Cinemas = new Microsoft.AspNetCore.Mvc.Rendering.SelectList(
                    cinemas, "CinemaID", "CinemaName");
            }

            return View(new CreateSessionViewModel());
        }

        [HttpGet]
        public IActionResult GetTheaters(int cinemaID)
        {
            // 確認目前登入者是否為管理員
            if (!IsAdmin())
            {
                return Unauthorized();
            }

            string connectionString =
                _configuration.GetConnectionString("DefaultConnection")!;

            List<object> theaters = new List<object>();

            using (SqlConnection connection =
                new SqlConnection(connectionString))
            {
                connection.Open();

                string sql = @"
                    SELECT TheaterID, TheaterName
                    FROM Theater
                    WHERE CinemaID = @CinemaID
                    ORDER BY TheaterName;
                ";

                using (SqlCommand command =
                    new SqlCommand(sql, connection))
                {
                    command.Parameters.AddWithValue("@CinemaID", cinemaID);

                    using (SqlDataReader reader = command.ExecuteReader())
                    {
                        while (reader.Read())
                        {
                            theaters.Add(new
                            {
                                TheaterID = Convert.ToInt32(reader["TheaterID"]),
                                TheaterName = reader["TheaterName"].ToString()
                            });
                        }
                    }
                }
            }

            return Json(theaters);
        }

        [HttpPost]
        [ValidateAntiForgeryToken]
        public IActionResult CreateSession(CreateSessionViewModel model)
        {
            // 1. 確認目前登入者是否為管理員
            if (!IsAdmin())
            {
                return RedirectToAction("Login", "Account");
            }

            // 2. 檢查電影、影城、影廳 ID 是否有效
            if (model.MovieID <= 0 ||
                model.CinemaID <= 0 ||
                model.TheaterID <= 0)
            {
                ModelState.AddModelError("", "請選擇電影、影城及影廳。");
            }

            // 資料庫連線字串
            string connectionString =
                _configuration.GetConnectionString("DefaultConnection")!;

            // 3. 檢查表單資料是否通過驗證
            if (!ModelState.IsValid)
            {

                using (SqlConnection connection =
                    new SqlConnection(connectionString))
                {
                    connection.Open();

                    // 重新載入已上架電影
                    string movieSql = @"
                        SELECT MovieID, Title
                        FROM Movie
                        WHERE IsPublished = 1
                        ORDER BY Title;
                    ";

                    List<object> movies = new List<object>();

                    using (SqlCommand command =
                        new SqlCommand(movieSql, connection))
                    using (SqlDataReader reader = command.ExecuteReader())
                    {
                        while (reader.Read())
                        {
                            movies.Add(new
                            {
                                MovieID = Convert.ToInt32(reader["MovieID"]),
                                Title = reader["Title"].ToString()
                            });
                        }
                    }

                    // 重新載入啟用中的影城
                    string cinemaSql = @"
                        SELECT CinemaID, CinemaName
                        FROM Cinema
                        WHERE IsActive = 1
                        ORDER BY CinemaName;
                    ";

                    List<object> cinemas = new List<object>();

                    using (SqlCommand command =
                        new SqlCommand(cinemaSql, connection))
                    using (SqlDataReader reader = command.ExecuteReader())
                    {
                        while (reader.Read())
                        {
                            cinemas.Add(new
                            {
                                CinemaID = Convert.ToInt32(reader["CinemaID"]),
                                CinemaName = reader["CinemaName"].ToString()
                            });
                        }
                    }

                    ViewBag.Movies =
                        new Microsoft.AspNetCore.Mvc.Rendering.SelectList(
                            movies, "MovieID", "Title", model.MovieID);

                    ViewBag.Cinemas =
                        new Microsoft.AspNetCore.Mvc.Rendering.SelectList(
                            cinemas, "CinemaID", "CinemaName", model.CinemaID);
                }

                return View(model);
            }

            // 4. 檢查電影、影城及影廳是否有效
            
            // 儲存電影片長，供後續時間衝突檢查使用
            int duration = 0;

            using (SqlConnection connection =
                new SqlConnection(connectionString))
            {
                connection.Open();

                string checkSql = @"
                    SELECT COUNT(*), MAX(m.Duration)
                    FROM Movie m
                    INNER JOIN Theater t
                        ON t.TheaterID = @TheaterID
                    INNER JOIN Cinema c
                        ON c.CinemaID = t.CinemaID
                    WHERE m.MovieID = @MovieID
                    AND m.IsPublished = 1
                    AND c.CinemaID = @CinemaID
                    AND c.IsActive = 1;
                ";

                using (SqlCommand command =
                    new SqlCommand(checkSql, connection))
                {
                    command.Parameters.AddWithValue("@MovieID", model.MovieID);
                    command.Parameters.AddWithValue("@CinemaID", model.CinemaID);
                    command.Parameters.AddWithValue("@TheaterID", model.TheaterID);

                    using (SqlDataReader reader = command.ExecuteReader())
                    {
                        if (!reader.Read() || Convert.ToInt32(reader[0]) == 0)
                        {
                            return BadRequest("電影、影城或影廳資料無效。");
                        }

                        // 取得電影片長
                        duration = Convert.ToInt32(reader[1]);
                    }
                }
            }

            // 5. 計算新場次結束時間（電影片長 + 15 分鐘清場）
            DateTime newSessionEndTime =
                model.StartTime.AddMinutes(duration + 15);

            // 6. 檢查同一影廳是否已有時間衝突的場次
            using (SqlConnection connection =
                new SqlConnection(connectionString))
            {
                connection.Open();

                string conflictSql = @"
                    SELECT COUNT(*)
                    FROM MovieSession ms
                    INNER JOIN Movie m
                        ON m.MovieID = ms.MovieID
                    WHERE ms.TheaterID = @TheaterID
                    AND ms.IsActive = 1
                    AND ms.StartTime < @NewEndTime
                    AND DATEADD(MINUTE, m.Duration + 15, ms.StartTime) > @NewStartTime;
                ";

                using (SqlCommand command =
                    new SqlCommand(conflictSql, connection))
                {
                    command.Parameters.AddWithValue("@TheaterID", model.TheaterID);
                    command.Parameters.AddWithValue("@NewStartTime", model.StartTime);
                    command.Parameters.AddWithValue("@NewEndTime", newSessionEndTime);

                    int conflictCount =
                        Convert.ToInt32(command.ExecuteScalar());

                    if (conflictCount > 0)
                    {
                        return BadRequest("此影廳在該時段已有其他場次，請選擇其他時間。");
                    }
                }
            }

            // 7. 檢查開演時間必須在未來
            if (model.StartTime <= DateTime.Now)
            {
                return BadRequest("開演時間必須晚於現在。");
            }

            // 8. 檢查票價範圍
            if (model.TicketBasePrice < 1 ||
                model.TicketBasePrice > 10000)
            {
                return BadRequest("票價必須介於 1 到 10000 元。");
            }

            // 9. 新增場次及自動建立座位
            using (SqlConnection connection =
                new SqlConnection(connectionString))
            {
                connection.Open();

                // 使用 Serializable，避免同時新增場次造成時間衝突
                using (SqlTransaction transaction =
                    connection.BeginTransaction(IsolationLevel.Serializable))
                {
                    try
                    {
                        // 再次檢查場次時間，避免交易期間發生衝突
                        string conflictSql = @"
                            SELECT COUNT(*)
                            FROM MovieSession ms
                            INNER JOIN Movie m
                                ON m.MovieID = ms.MovieID
                            WHERE ms.TheaterID = @TheaterID
                            AND ms.IsActive = 1
                            AND ms.StartTime < @NewEndTime
                            AND DATEADD(MINUTE, m.Duration + 15, ms.StartTime) > @NewStartTime;
                        ";

                        using (SqlCommand command =
                            new SqlCommand(conflictSql, connection, transaction))
                        {
                            command.Parameters.AddWithValue("@TheaterID", model.TheaterID);
                            command.Parameters.AddWithValue("@NewStartTime", model.StartTime);
                            command.Parameters.AddWithValue("@NewEndTime", newSessionEndTime);

                            int conflictCount =
                                Convert.ToInt32(command.ExecuteScalar());

                            if (conflictCount > 0)
                            {
                                transaction.Rollback();

                                return BadRequest(
                                    "此影廳在該時段已有其他場次，請選擇其他時間。");
                            }
                        }

                        int seatCount = InsertSession(connection, transaction,
                            model.MovieID, model.TheaterID,
                            model.StartTime, model.TicketBasePrice);

                        // 確認影廳至少有一個座位
                        if (seatCount <= 0)
                        {
                            transaction.Rollback();

                            return BadRequest("此影廳沒有座位資料，無法新增場次。");
                        }

                        // 全部成功才提交
                        transaction.Commit();
                    }
                    catch
                    {
                        transaction.Rollback();
                        throw;
                    }
                }
            }

            // 新增成功，返回場次管理頁面
            TempData["SuccessMessage"] = "新增場次成功，並已自動建立座位！";

            return RedirectToAction("Sessions");
        }

        // 顯示新增電影表單
        public IActionResult CreateMovie()
        {
            if (!IsAdmin())
            {
                return RedirectToAction("Login", "Account");
            }

            using var connection = OpenConnection();
            FillTheaterList(connection);
            return View(new CreateMovieViewModel());
        }

        [HttpPost]
        [ValidateAntiForgeryToken]
        public IActionResult CreateMovie(CreateMovieViewModel model)
        {
            if (!IsAdmin())
            {
                return RedirectToAction("Login", "Account");
            }

            using var connection = OpenConnection();

            if (ModelState.IsValid)
            {
                string? error = InsertMovie(connection, model);

                if (error != null)
                {
                    ModelState.AddModelError("", error);
                }
            }

            if (!ModelState.IsValid)
            {
                FillTheaterList(connection);
                return View(model);
            }

            TempData["MovieSuccess"] = model.Sessions.Count == 0
                ? "電影新增成功！"
                : $"電影新增成功，並建立 {model.Sessions.Count} 個場次！";

            return RedirectToAction("Manage");
        }

        // 電影和場次一起新增，任一場次失敗就全部不存。回傳錯誤訊息；成功時回傳 null
        private static string? InsertMovie(SqlConnection connection, CreateMovieViewModel model)
        {
            using var transaction = connection.BeginTransaction(IsolationLevel.Serializable);

            try
            {
                int movieID;

                using (var command = new SqlCommand(@"
                    INSERT INTO Movie
                    (Title, Rating, Description, Duration,
                    ReleaseDate, PosterURL, IsPublished)
                    VALUES
                    (@Title, @Rating, @Description, @Duration,
                    @ReleaseDate, @PosterURL, 1);

                    SELECT CAST(SCOPE_IDENTITY() AS INT);", connection, transaction))
                {
                    command.Parameters.AddWithValue("@Title", model.Title);
                    command.Parameters.AddWithValue("@Rating", model.Rating);
                    command.Parameters.AddWithValue(
                        "@Description",
                        (object?)model.Description ?? DBNull.Value);
                    command.Parameters.AddWithValue("@Duration", model.Duration);
                    command.Parameters.AddWithValue("@ReleaseDate", model.ReleaseDate);
                    command.Parameters.AddWithValue(
                        "@PosterURL",
                        (object?)model.PosterURL ?? DBNull.Value);

                    movieID = Convert.ToInt32(command.ExecuteScalar());
                }

                for (int i = 0; i < model.Sessions.Count; i++)
                {
                    NewSessionRow row = model.Sessions[i];
                    DateTime start = row.StartTime!.Value;
                    string label = $"第 {i + 1} 個場次：";

                    if (start <= DateTime.Now)
                    {
                        return label + "開演時間必須晚於現在。";
                    }

                    using (var command = new SqlCommand(@"
                        SELECT COUNT(*)
                        FROM Theater t
                        INNER JOIN Cinema c ON c.CinemaID = t.CinemaID
                        WHERE t.TheaterID = @TheaterID AND c.IsActive = 1;",
                        connection, transaction))
                    {
                        command.Parameters.AddWithValue("@TheaterID", row.TheaterID);

                        if (Convert.ToInt32(command.ExecuteScalar()) == 0)
                        {
                            return label + "影廳資料無效。";
                        }
                    }

                    // 同一交易內，也會檢查到前面剛新增的場次
                    if (HasTimeConflict(connection, transaction, row.TheaterID,
                            start, model.Duration, 0))
                    {
                        return label + "此影廳在該時段已有其他場次，請選擇其他時間。";
                    }

                    if (InsertSession(connection, transaction, movieID,
                            row.TheaterID, start, row.TicketBasePrice) <= 0)
                    {
                        return label + "此影廳沒有座位資料，無法新增場次。";
                    }
                }

                transaction.Commit();
                return null;
            }
            catch (SqlException ex) when (ex.Number is 2601 or 2627)
            {
                return "有場次的影廳與開演時間和現有場次重複（可能是已停用的場次），請選擇其他時間。";
            }
        }

        // 新增場次並建立該影廳的所有座位，回傳建立的座位數
        private static int InsertSession(
            SqlConnection connection, SqlTransaction transaction,
            int movieID, int theaterID, DateTime start, decimal price)
        {
            using var command = new SqlCommand(@"
                INSERT INTO MovieSession
                (MovieID, TheaterID, StartTime, TicketBasePrice, IsActive, CreatedAt)
                VALUES
                (@MovieID, @TheaterID, @StartTime, @TicketBasePrice, 1, SYSDATETIME());

                DECLARE @SessionID INT = SCOPE_IDENTITY();

                INSERT INTO SessionSeat (SessionID, SeatID, Status)
                SELECT @SessionID, SeatID, 'Available'
                FROM Seat
                WHERE TheaterID = @TheaterID;

                SELECT @@ROWCOUNT;", connection, transaction);
            command.Parameters.AddWithValue("@MovieID", movieID);
            command.Parameters.AddWithValue("@TheaterID", theaterID);
            command.Parameters.AddWithValue("@StartTime", start);
            command.Parameters.AddWithValue("@TicketBasePrice", price);
            return Convert.ToInt32(command.ExecuteScalar());
        }

        // 場次用的影廳清單（依影城分組）
        private void FillTheaterList(SqlConnection connection)
        {
            var theaters = new List<Microsoft.AspNetCore.Mvc.Rendering.SelectListItem>();
            var cinemas = new Dictionary<string, Microsoft.AspNetCore.Mvc.Rendering.SelectListGroup>();

            using var command = new SqlCommand(@"
                SELECT t.TheaterID, t.TheaterName, c.CinemaName
                FROM Theater t
                INNER JOIN Cinema c ON c.CinemaID = t.CinemaID
                WHERE c.IsActive = 1
                ORDER BY c.CinemaName, t.TheaterName;", connection);
            using var reader = command.ExecuteReader();

            while (reader.Read())
            {
                string cinema = reader.GetString(2);

                if (!cinemas.ContainsKey(cinema))
                {
                    cinemas[cinema] = new() { Name = cinema };
                }

                theaters.Add(new(reader.GetString(1), reader.GetInt32(0).ToString())
                {
                    Group = cinemas[cinema]
                });
            }

            ViewBag.Theaters = theaters;
        }

        // 顯示編輯電影表單
        public IActionResult EditMovie(int id)
        {
            if (!IsAdmin())
            {
                return RedirectToAction("Login", "Account");
            }

            string connectionString =
                _configuration.GetConnectionString("DefaultConnection")!;

            using (SqlConnection connection = new SqlConnection(connectionString))
            {
                connection.Open();

                string sql = @"
                    SELECT MovieID, Title, Rating, Description,
                        Duration, ReleaseDate, PosterURL
                    FROM Movie
                    WHERE MovieID = @MovieID;";

                using (SqlCommand command = new SqlCommand(sql, connection))
                {
                    command.Parameters.AddWithValue("@MovieID", id);

                    using (SqlDataReader reader = command.ExecuteReader())
                    {
                        if (!reader.Read())
                        {
                            return NotFound();
                        }

                        EditMovieViewModel model = new EditMovieViewModel
                        {
                            MovieID = Convert.ToInt32(reader["MovieID"]),
                            Title = reader["Title"].ToString()!,
                            Rating = reader["Rating"].ToString()!,
                            Description = reader["Description"] == DBNull.Value
                                ? null
                                : reader["Description"].ToString(),
                            Duration = Convert.ToInt32(reader["Duration"]),
                            ReleaseDate = Convert.ToDateTime(reader["ReleaseDate"]),
                            PosterURL = reader["PosterURL"] == DBNull.Value
                                ? null
                                : reader["PosterURL"].ToString()
                        };

                        return View(model);
                    }
                }
            }
        }

        [HttpPost]
        [ValidateAntiForgeryToken]
        public IActionResult EditMovie(EditMovieViewModel model)
        {
            if (!IsAdmin())
            {
                return RedirectToAction("Login", "Account");
            }

            if (!ModelState.IsValid)
            {
                return View(model);
            }

            string connectionString =
                _configuration.GetConnectionString("DefaultConnection")!;

            using (SqlConnection connection = new SqlConnection(connectionString))
            {
                connection.Open();

                string sql = @"
                    UPDATE Movie
                    SET Title = @Title,
                        Rating = @Rating,
                        Description = @Description,
                        Duration = @Duration,
                        ReleaseDate = @ReleaseDate,
                        PosterURL = @PosterURL
                    WHERE MovieID = @MovieID;";

                using (SqlCommand command = new SqlCommand(sql, connection))
                {
                    command.Parameters.AddWithValue("@MovieID", model.MovieID);
                    command.Parameters.AddWithValue("@Title", model.Title);
                    command.Parameters.AddWithValue("@Rating", model.Rating);
                    command.Parameters.AddWithValue(
                        "@Description",
                        (object?)model.Description ?? DBNull.Value);
                    command.Parameters.AddWithValue("@Duration", model.Duration);
                    command.Parameters.AddWithValue("@ReleaseDate", model.ReleaseDate);
                    command.Parameters.AddWithValue(
                        "@PosterURL",
                        (object?)model.PosterURL ?? DBNull.Value);

                    int rows = command.ExecuteNonQuery();

                    if (rows == 0)
                    {
                        return NotFound();
                    }
                }
            }

            TempData["MovieSuccess"] = "電影資料修改成功！";

            return RedirectToAction("Manage");
        }

        [HttpPost]
        [ValidateAntiForgeryToken]
        public IActionResult ToggleMoviePublished(int id)
        {
            if (!IsAdmin())
            {
                return RedirectToAction("Login", "Account");
            }

            string connectionString =
                _configuration.GetConnectionString("DefaultConnection")!;

            using (SqlConnection connection = new SqlConnection(connectionString))
            {
                connection.Open();

                string sql = @"
                    UPDATE Movie
                    SET IsPublished =
                        CASE
                            WHEN IsPublished = 1 THEN 0
                            ELSE 1
                        END
                    WHERE MovieID = @MovieID;";

                using (SqlCommand command = new SqlCommand(sql, connection))
                {
                    command.Parameters.AddWithValue("@MovieID", id);

                    int rows = command.ExecuteNonQuery();

                    if (rows == 0)
                    {
                        return NotFound();
                    }
                }
            }

            TempData["MovieSuccess"] = "電影上架狀態修改成功！";

            return RedirectToAction("Manage");
        }


    }
}
