using System.Data;
using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.Mvc.Rendering;
using Microsoft.Data.SqlClient;
using MovieBookingWeb.Models;

namespace MovieBookingWeb.Controllers
{
    // 管理員：修改／刪除／停用場次，以及取消訂單中的指定票券
    public partial class MovieController
    {
        // 場次有人訂票後不能修改或刪除（會讓訂單壞掉），只能停用
        private static int CountBookings(
            SqlConnection connection, SqlTransaction? transaction, int sessionID)
        {
            using var command = new SqlCommand(
                "SELECT COUNT(*) FROM Booking WHERE SessionID = @SessionID;",
                connection, transaction);
            command.Parameters.AddWithValue("@SessionID", sessionID);
            return Convert.ToInt32(command.ExecuteScalar());
        }

        // 同一影廳是否已有時間重疊的啟用場次（片長 + 15 分鐘清場）
        private static bool HasTimeConflict(
            SqlConnection connection, SqlTransaction? transaction,
            int theaterID, DateTime start, int duration, int excludeSessionID)
        {
            using var command = new SqlCommand(@"
                SELECT COUNT(*)
                FROM MovieSession ms
                INNER JOIN Movie m ON m.MovieID = ms.MovieID
                WHERE ms.TheaterID = @TheaterID
                  AND ms.IsActive = 1
                  AND ms.SessionID <> @ExcludeSessionID
                  AND ms.StartTime < @NewEnd
                  AND DATEADD(MINUTE, m.Duration + 15, ms.StartTime) > @NewStart;",
                connection, transaction);
            command.Parameters.AddWithValue("@TheaterID", theaterID);
            command.Parameters.AddWithValue("@ExcludeSessionID", excludeSessionID);
            command.Parameters.AddWithValue("@NewStart", start);
            command.Parameters.AddWithValue("@NewEnd", start.AddMinutes(duration + 15));
            return Convert.ToInt32(command.ExecuteScalar()) > 0;
        }

        // 修改場次畫面
        [HttpGet]
        public IActionResult EditSession(int id)
        {
            if (!IsAdmin())
            {
                return RedirectToAction("Login", "Account");
            }

            using var connection = OpenConnection();

            EditSessionViewModel? model = null;

            using (var command = new SqlCommand(@"
                SELECT ms.SessionID, ms.MovieID, ms.TheaterID, t.CinemaID,
                       ms.StartTime, ms.TicketBasePrice
                FROM MovieSession ms
                INNER JOIN Theater t ON t.TheaterID = ms.TheaterID
                WHERE ms.SessionID = @SessionID;", connection))
            {
                command.Parameters.AddWithValue("@SessionID", id);
                using var reader = command.ExecuteReader();

                if (reader.Read())
                {
                    model = new EditSessionViewModel
                    {
                        SessionID = reader.GetInt32(0),
                        MovieID = reader.GetInt32(1),
                        TheaterID = reader.GetInt32(2),
                        CinemaID = reader.GetInt32(3),
                        StartTime = reader.GetDateTime(4),
                        TicketBasePrice = reader.GetDecimal(5)
                    };
                }
            }

            if (model == null)
            {
                return NotFound();
            }

            if (CountBookings(connection, null, id) > 0)
            {
                TempData["SessionError"] = "這個場次已經有訂單，不能修改，請改用「停用」。";
                return RedirectToAction("Sessions");
            }

            if (model.StartTime <= DateTime.Now)
            {
                TempData["SessionError"] = "這個場次已經開演，不能修改。";
                return RedirectToAction("Sessions");
            }

            FillSessionLists(connection, model);
            return View(model);
        }

        // 儲存修改後的場次
        [HttpPost]
        [ValidateAntiForgeryToken]
        public IActionResult EditSession(EditSessionViewModel model)
        {
            if (!IsAdmin())
            {
                return RedirectToAction("Login", "Account");
            }

            using var connection = OpenConnection();

            if (ModelState.IsValid)
            {
                string? error = UpdateSession(connection, model);

                if (error != null)
                {
                    ModelState.AddModelError("", error);
                }
            }

            if (!ModelState.IsValid)
            {
                FillSessionLists(connection, model);
                return View(model);
            }

            TempData["SessionSuccess"] = "場次已修改。";
            return RedirectToAction("Sessions");
        }

        // 回傳錯誤訊息；成功時回傳 null
        private static string? UpdateSession(SqlConnection connection, EditSessionViewModel model)
        {
            // Serializable：避免同時有人訂票或新增場次
            using var transaction = connection.BeginTransaction(IsolationLevel.Serializable);

            try
            {
                if (CountBookings(connection, transaction, model.SessionID) > 0)
                {
                    return "這個場次已經有訂單，不能修改。";
                }

                int oldTheaterID;

                using (var command = new SqlCommand(
                    "SELECT TheaterID FROM MovieSession WHERE SessionID = @SessionID;",
                    connection, transaction))
                {
                    command.Parameters.AddWithValue("@SessionID", model.SessionID);
                    object? result = command.ExecuteScalar();

                    if (result == null)
                    {
                        return "找不到這個場次。";
                    }

                    oldTheaterID = Convert.ToInt32(result);
                }

                // 電影要已上架，影廳要屬於所選影城
                int duration;

                using (var command = new SqlCommand(@"
                    SELECT m.Duration
                    FROM Movie m
                    INNER JOIN Theater t ON t.TheaterID = @TheaterID
                    INNER JOIN Cinema c ON c.CinemaID = t.CinemaID
                    WHERE m.MovieID = @MovieID
                      AND m.IsPublished = 1
                      AND c.CinemaID = @CinemaID
                      AND c.IsActive = 1;", connection, transaction))
                {
                    command.Parameters.AddWithValue("@MovieID", model.MovieID);
                    command.Parameters.AddWithValue("@CinemaID", model.CinemaID);
                    command.Parameters.AddWithValue("@TheaterID", model.TheaterID);
                    object? result = command.ExecuteScalar();

                    if (result == null)
                    {
                        return "電影、影城或影廳資料無效。";
                    }

                    duration = Convert.ToInt32(result);
                }

                if (model.StartTime <= DateTime.Now)
                {
                    return "開演時間必須晚於現在。";
                }

                if (HasTimeConflict(connection, transaction, model.TheaterID,
                        model.StartTime, duration, model.SessionID))
                {
                    return "此影廳在該時段已有其他場次，請選擇其他時間。";
                }

                using (var command = new SqlCommand(@"
                    UPDATE MovieSession
                    SET MovieID = @MovieID,
                        TheaterID = @TheaterID,
                        StartTime = @StartTime,
                        TicketBasePrice = @Price
                    WHERE SessionID = @SessionID;", connection, transaction))
                {
                    command.Parameters.AddWithValue("@MovieID", model.MovieID);
                    command.Parameters.AddWithValue("@TheaterID", model.TheaterID);
                    command.Parameters.AddWithValue("@StartTime", model.StartTime);
                    command.Parameters.AddWithValue("@Price", model.TicketBasePrice);
                    command.Parameters.AddWithValue("@SessionID", model.SessionID);
                    command.ExecuteNonQuery();
                }

                // 換影廳時，座位也要換成新影廳的座位（這個場次沒有訂單，可以直接重建）
                if (oldTheaterID != model.TheaterID)
                {
                    using var command = new SqlCommand(@"
                        DELETE FROM SessionSeat WHERE SessionID = @SessionID;

                        INSERT INTO SessionSeat (SessionID, SeatID, Status)
                        SELECT @SessionID, SeatID, 'Available'
                        FROM Seat
                        WHERE TheaterID = @TheaterID;

                        SELECT @@ROWCOUNT;", connection, transaction);
                    command.Parameters.AddWithValue("@SessionID", model.SessionID);
                    command.Parameters.AddWithValue("@TheaterID", model.TheaterID);

                    if (Convert.ToInt32(command.ExecuteScalar()) <= 0)
                    {
                        return "這個影廳沒有座位資料，無法使用。";
                    }
                }

                transaction.Commit();
                return null;
            }
            catch (SqlException ex) when (ex.Number is 2601 or 2627)
            {
                // UQ_Theater_StartTime：同影廳同時間已有場次（可能是已停用的）
                return "此影廳在這個開演時間已有場次（可能是已停用的場次），請選擇其他時間。";
            }
        }

        // 下拉選單：電影、影城、所選影城的影廳
        private void FillSessionLists(SqlConnection connection, CreateSessionViewModel model)
        {
            List<object> Read(string sql, Action<SqlCommand>? setup = null)
            {
                var items = new List<object>();
                using var command = new SqlCommand(sql, connection);
                setup?.Invoke(command);
                using var reader = command.ExecuteReader();

                while (reader.Read())
                {
                    items.Add(new { Id = reader.GetInt32(0), Name = reader.GetString(1) });
                }

                return items;
            }

            var movies = Read(@"
                SELECT MovieID, Title FROM Movie
                WHERE IsPublished = 1 OR MovieID = @MovieID
                ORDER BY Title;",
                c => c.Parameters.AddWithValue("@MovieID", model.MovieID));
            var cinemas = Read(@"
                SELECT CinemaID, CinemaName FROM Cinema
                WHERE IsActive = 1 OR CinemaID = @CinemaID
                ORDER BY CinemaName;",
                c => c.Parameters.AddWithValue("@CinemaID", model.CinemaID));
            var theaters = Read(@"
                SELECT TheaterID, TheaterName FROM Theater
                WHERE CinemaID = @CinemaID
                ORDER BY TheaterName;",
                c => c.Parameters.AddWithValue("@CinemaID", model.CinemaID));

            ViewBag.Movies = new SelectList(movies, "Id", "Name", model.MovieID);
            ViewBag.Cinemas = new SelectList(cinemas, "Id", "Name", model.CinemaID);
            ViewBag.Theaters = new SelectList(theaters, "Id", "Name", model.TheaterID);
        }

        // 刪除沒有訂單的場次
        [HttpPost]
        [ValidateAntiForgeryToken]
        public IActionResult DeleteSession(int id)
        {
            if (!IsAdmin())
            {
                return RedirectToAction("Login", "Account");
            }

            using var connection = OpenConnection();
            using var transaction = connection.BeginTransaction(IsolationLevel.Serializable);

            try
            {
                if (CountBookings(connection, transaction, id) > 0)
                {
                    TempData["SessionError"] = "這個場次已經有訂單，不能刪除，請改用「停用」。";
                    return RedirectToAction("Sessions");
                }

                using var command = new SqlCommand(@"
                    DELETE FROM SessionSeat WHERE SessionID = @SessionID;
                    DELETE FROM MovieSession WHERE SessionID = @SessionID;
                    SELECT @@ROWCOUNT;", connection, transaction);
                command.Parameters.AddWithValue("@SessionID", id);

                if (Convert.ToInt32(command.ExecuteScalar()) == 0)
                {
                    TempData["SessionError"] = "找不到這個場次。";
                    return RedirectToAction("Sessions");
                }

                transaction.Commit();
                TempData["SessionSuccess"] = "場次已刪除。";
            }
            catch (SqlException)
            {
                TempData["SessionError"] = "刪除失敗，這個場次可能剛被訂票，請改用「停用」。";
            }

            return RedirectToAction("Sessions");
        }

        // 停用／啟用場次：停用後客人看不到也不能訂，原有訂單不受影響
        [HttpPost]
        [ValidateAntiForgeryToken]
        public IActionResult ToggleSession(int id)
        {
            if (!IsAdmin())
            {
                return RedirectToAction("Login", "Account");
            }

            using var connection = OpenConnection();

            int theaterID, duration;
            DateTime startTime;
            bool isActive;

            using (var command = new SqlCommand(@"
                SELECT ms.TheaterID, ms.StartTime, ms.IsActive, m.Duration
                FROM MovieSession ms
                INNER JOIN Movie m ON m.MovieID = ms.MovieID
                WHERE ms.SessionID = @SessionID;", connection))
            {
                command.Parameters.AddWithValue("@SessionID", id);
                using var reader = command.ExecuteReader();

                if (!reader.Read())
                {
                    return NotFound();
                }

                theaterID = reader.GetInt32(0);
                startTime = reader.GetDateTime(1);
                isActive = reader.GetBoolean(2);
                duration = reader.GetInt32(3);
            }

            // 重新啟用時，不能和同影廳其他啟用中的場次重疊
            if (!isActive && HasTimeConflict(connection, null, theaterID, startTime, duration, id))
            {
                TempData["SessionError"] = "此影廳在該時段已有其他場次，無法重新啟用。";
                return RedirectToAction("Sessions");
            }

            using (var command = new SqlCommand(
                "UPDATE MovieSession SET IsActive = @IsActive WHERE SessionID = @SessionID;",
                connection))
            {
                command.Parameters.AddWithValue("@IsActive", !isActive);
                command.Parameters.AddWithValue("@SessionID", id);
                command.ExecuteNonQuery();
            }

            TempData["SessionSuccess"] = isActive ? "場次已停用。" : "場次已重新啟用。";
            return RedirectToAction("Sessions");
        }

        // 管理員取消訂單中的指定票券
        [HttpPost]
        [ValidateAntiForgeryToken]
        public IActionResult AdminCancelSeat(int bookingID, int bookingSeatID, string? reason)
        {
            if (!IsAdmin())
            {
                return RedirectToAction("Login", "Account");
            }

            int adminID = HttpContext.Session.GetInt32("MemberID")!.Value;
            reason = reason?.Trim();

            if (reason is { Length: > 100 })
            {
                reason = reason[..100];
            }

            try
            {
                using var connection = OpenConnection();
                using var command = new SqlCommand("dbo.usp_AdminCancelBookingSeat", connection)
                {
                    CommandType = CommandType.StoredProcedure
                };
                command.Parameters.AddWithValue("@BookingID", bookingID);
                command.Parameters.AddWithValue("@AdminID", adminID);
                command.Parameters.AddWithValue("@BookingSeatID", bookingSeatID);
                command.Parameters.AddWithValue("@Reason", (object?)reason ?? DBNull.Value);
                command.ExecuteNonQuery();

                TempData["AdminCancelSuccess"] = "票券已取消，座位已釋出。";
            }
            catch (SqlException ex)
            {
                TempData["AdminCancelError"] = ex.Message;
            }

            return RedirectToAction("AdminBookingDetails", new { id = bookingID });
        }
    }
}
