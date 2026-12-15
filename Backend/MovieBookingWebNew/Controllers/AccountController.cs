
using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.Identity;
using Microsoft.Data.SqlClient;
using MovieBookingWeb.Models;

namespace MovieBookingWeb.Controllers
{
    public class AccountController : Controller
    {
        private readonly IConfiguration _configuration;

        public AccountController(IConfiguration configuration)
        {
            _configuration = configuration;
        }

        // 顯示註冊頁面
        [HttpGet]
        public IActionResult Register()
        {
            return View();
        }

        [HttpGet]
        public IActionResult Login()
        {
            return View();
        }


        // 接收會員登入資料
        [HttpPost]
        [ValidateAntiForgeryToken]
        public IActionResult Login(LoginViewModel model, string? returnUrl)
        {
            if (!ModelState.IsValid)
            {
                return View(model);
            }

            string connectionString =
                _configuration.GetConnectionString("DefaultConnection")!;

            using (SqlConnection connection =
                new SqlConnection(connectionString))
            {
                connection.Open();

                string sql = @"
                    SELECT MemberID, Name, Email, PasswordHash, Role
                    FROM Member
                    WHERE Email = @Email;
                ";

                using (SqlCommand command =
                    new SqlCommand(sql, connection))
                {
                    command.Parameters.AddWithValue("@Email", model.Email);

                    using (SqlDataReader reader = command.ExecuteReader())
                    {
                        if (!reader.Read())
                        {
                            ModelState.AddModelError(
                                "",
                                "電子郵件或密碼錯誤。");

                            return View(model);
                        }

                        int memberID =
                            Convert.ToInt32(reader["MemberID"]);

                        string name =
                            reader["Name"].ToString()!;

                        string email =
                            reader["Email"].ToString()!;

                        string passwordHash =
                            reader["PasswordHash"].ToString()!;

                        string role =
                            reader["Role"].ToString()!;

                        var passwordHasher =
                            new PasswordHasher<LoginViewModel>();

                        var result = passwordHasher.VerifyHashedPassword(
                            model,
                            passwordHash,
                            model.Password);

                        if (result == PasswordVerificationResult.Failed)
                        {
                            ModelState.AddModelError(
                                "",
                                "電子郵件或密碼錯誤。");

                            return View(model);
                        }

                        // 暫時保存登入會員資訊
                        HttpContext.Session.SetInt32("MemberID", memberID);
                        HttpContext.Session.SetString("MemberName", name);
                        HttpContext.Session.SetString("MemberEmail", email);
                        HttpContext.Session.SetString("MemberRole", role);
                    }
                }
            }

            // 登入前停在購票流程時，登入後回到原頁面（只接受站內網址）
            if (Url.IsLocalUrl(returnUrl))
            {
                return LocalRedirect(returnUrl);
            }

            return RedirectToAction("Index", "Movie");
        }


        // 接收註冊資料
        [HttpPost]
        [ValidateAntiForgeryToken]
        public IActionResult Register(RegisterViewModel model)
        {
            // 生日必須是過去的合理日期
            if (model.BirthDate != null && !IsValidBirthDate(model.BirthDate.Value))
            {
                ModelState.AddModelError("BirthDate", "生日日期不正確");
            }

            // 檢查表單資料
            if (!ModelState.IsValid)
            {
                return View(model);
            }

            string connectionString =
                _configuration.GetConnectionString("DefaultConnection")!;

            using (SqlConnection connection =
                new SqlConnection(connectionString))
            {
                connection.Open();

                // 檢查 Email 是否已經註冊
                string checkSql = @"
                    SELECT COUNT(*)
                    FROM Member
                    WHERE Email = @Email;
                ";

                using (SqlCommand command =
                    new SqlCommand(checkSql, connection))
                {
                    command.Parameters.AddWithValue("@Email", model.Email);

                    int count = Convert.ToInt32(command.ExecuteScalar());

                    if (count > 0)
                    {
                        ModelState.AddModelError(
                            "Email",
                            "此 Email 已經註冊過了。");

                        return View(model);
                    }
                }

                // 使用 ASP.NET Core PasswordHasher 產生密碼雜湊
                var passwordHasher =
                    new PasswordHasher<RegisterViewModel>();

                string passwordHash =
                    passwordHasher.HashPassword(model, model.Password);

                // 新增會員資料
                string insertSql = @"
                    INSERT INTO Member
                    (Name, Phone, Email, PasswordHash, Role, BirthDate)
                    VALUES
                    (@Name, @Phone, @Email, @PasswordHash, 'User', @BirthDate);
                ";

                using (SqlCommand command =
                    new SqlCommand(insertSql, connection))
                {
                    command.Parameters.AddWithValue("@BirthDate", model.BirthDate!.Value.Date);
                    command.Parameters.AddWithValue("@Name", model.Name);
                    command.Parameters.AddWithValue("@Phone", model.Phone);
                    command.Parameters.AddWithValue("@Email", model.Email);
                    command.Parameters.AddWithValue(
                        "@PasswordHash", passwordHash);

                    try
                    {
                        command.ExecuteNonQuery();
                    }
                    // 同時註冊同一 Email 時，上面的檢查擋不到，由 UQ_Member_Email 擋下
                    catch (SqlException ex) when (ex.Number is 2601 or 2627)
                    {
                        ModelState.AddModelError("Email", "此 Email 已經註冊過了。");
                        return View(model);
                    }
                }
            }

            TempData["RegisterSuccess"] = "會員註冊成功！請登入。";

            return RedirectToAction("Login");
        }

        // 會員登出
        [HttpPost]
        [ValidateAntiForgeryToken]
        public IActionResult Logout()
        {
            HttpContext.Session.Clear();

            return RedirectToAction("Index", "Movie");
        }

        private static bool IsValidBirthDate(DateTime birthDate) =>
            birthDate.Date <= DateTime.Today && birthDate.Year >= 1900;

        // 顯示會員個人資料
        [HttpGet]
        public IActionResult Profile()
        {
            // 取得目前登入會員的 ID
            int? memberID = HttpContext.Session.GetInt32("MemberID");

            // 尚未登入就導向登入頁面
            if (memberID == null)
            {
                return RedirectToAction("Login");
            }

            string connectionString =
                _configuration.GetConnectionString("DefaultConnection")!;

            using (SqlConnection connection =
                new SqlConnection(connectionString))
            {
                connection.Open();

                string sql = @"
                    SELECT Name, Phone, Email, CreatedAt, BirthDate
                    FROM Member
                    WHERE MemberID = @MemberID;
                ";

                using (SqlCommand command =
                    new SqlCommand(sql, connection))
                {
                    command.Parameters.AddWithValue("@MemberID", memberID.Value);

                    using (SqlDataReader reader = command.ExecuteReader())
                    {
                        if (!reader.Read())
                        {
                            return NotFound();
                        }

                        // 將資料傳給 View
                        var model = new MemberProfileViewModel
                        {
                            Name = reader["Name"].ToString()!,
                            Phone = reader["Phone"].ToString()!,
                            Email = reader["Email"].ToString()!,
                            CreatedAt = Convert.ToDateTime(reader["CreatedAt"]),
                            BirthDate = reader["BirthDate"] as DateTime?,
                            BirthDateLocked = reader["BirthDate"] is not DBNull
                        };

                        return View(model);
                    }
                }
            }
        }

        // 接收會員修改後的資料
        [HttpPost]
        [ValidateAntiForgeryToken]
        public IActionResult UpdateProfile(MemberProfileViewModel model)
        {
            // 確認會員是否登入
            int? memberID = HttpContext.Session.GetInt32("MemberID");

            if (memberID == null)
            {
                return RedirectToAction("Login");
            }

            string connectionString =
                _configuration.GetConnectionString("DefaultConnection")!;

            // 生日已經填過就不能再改，以資料庫裡的為準
            DateTime? savedBirthDate;

            using (SqlConnection connection =
                new SqlConnection(connectionString))
            {
                connection.Open();

                using (SqlCommand command = new SqlCommand(
                    "SELECT BirthDate FROM Member WHERE MemberID = @MemberID;", connection))
                {
                    command.Parameters.AddWithValue("@MemberID", memberID.Value);
                    savedBirthDate = command.ExecuteScalar() as DateTime?;
                }
            }

            model.BirthDateLocked = savedBirthDate != null;

            if (savedBirthDate != null)
            {
                ModelState.Remove("BirthDate");
                model.BirthDate = savedBirthDate;
            }
            else if (model.BirthDate != null && !IsValidBirthDate(model.BirthDate.Value))
            {
                ModelState.AddModelError("BirthDate", "生日日期不正確");
            }

            // 檢查表單資料
            if (!ModelState.IsValid)
            {
                return View("Profile", model);
            }

            using (SqlConnection connection =
                new SqlConnection(connectionString))
            {
                connection.Open();

                // 更新目前登入會員的姓名與電話；生日只有尚未填寫時才會寫入
                string sql = @"
                    UPDATE Member
                    SET Name = @Name,
                        Phone = @Phone,
                        BirthDate = ISNULL(BirthDate, @BirthDate)
                    WHERE MemberID = @MemberID;
                ";

                using (SqlCommand command =
                    new SqlCommand(sql, connection))
                {
                    command.Parameters.AddWithValue("@BirthDate",
                        model.BirthDate?.Date ?? (object)DBNull.Value);
                    command.Parameters.AddWithValue("@Name", model.Name);
                    command.Parameters.AddWithValue("@Phone", model.Phone);
                    command.Parameters.AddWithValue("@MemberID", memberID.Value);

                    int rows = command.ExecuteNonQuery();

                    if (rows == 0)
                    {
                        return NotFound();
                    }
                }
            }

            // 更新 Session 中的會員姓名
            HttpContext.Session.SetString("MemberName", model.Name);

            TempData["ProfileSuccess"] = "會員資料修改成功！";

            return RedirectToAction("Profile");
        }

        // 顯示修改密碼頁面
        [HttpGet]
        public IActionResult ChangePassword()
        {
            // 確認會員是否登入
            int? memberID = HttpContext.Session.GetInt32("MemberID");

            if (memberID == null)
            {
                return RedirectToAction("Login");
            }

            return View();
        }

        // 接收修改密碼資料
        [HttpPost]
        [ValidateAntiForgeryToken]
        public IActionResult ChangePassword(ChangePasswordViewModel model)
        {
            // 確認會員是否登入
            int? memberID = HttpContext.Session.GetInt32("MemberID");

            if (memberID == null)
            {
                return RedirectToAction("Login");
            }

            // 檢查表單資料
            if (!ModelState.IsValid)
            {
                return View(model);
            }

            string connectionString =
                _configuration.GetConnectionString("DefaultConnection")!;

            using (SqlConnection connection =
                new SqlConnection(connectionString))
            {
                connection.Open();

                // 查詢目前會員的密碼雜湊
                string selectSql = @"
                    SELECT PasswordHash
                    FROM Member
                    WHERE MemberID = @MemberID;
                ";

                string? passwordHash;

                using (SqlCommand command =
                    new SqlCommand(selectSql, connection))
                {
                    command.Parameters.AddWithValue("@MemberID", memberID.Value);

                    passwordHash = command.ExecuteScalar()?.ToString();
                }

                if (string.IsNullOrEmpty(passwordHash))
                {
                    return NotFound();
                }

                // 驗證目前密碼
                var passwordHasher =
                    new PasswordHasher<ChangePasswordViewModel>();

                var result = passwordHasher.VerifyHashedPassword(
                    model,
                    passwordHash,
                    model.CurrentPassword);

                if (result == PasswordVerificationResult.Failed)
                {
                    ModelState.AddModelError(
                        "CurrentPassword",
                        "目前密碼錯誤。");

                    return View(model);
                }

                // 產生新密碼雜湊
                string newPasswordHash =
                    passwordHasher.HashPassword(model, model.NewPassword);

                // 更新資料庫密碼
                string updateSql = @"
                    UPDATE Member
                    SET PasswordHash = @PasswordHash
                    WHERE MemberID = @MemberID;
                ";

                using (SqlCommand command =
                    new SqlCommand(updateSql, connection))
                {
                    command.Parameters.AddWithValue(
                        "@PasswordHash", newPasswordHash);

                    command.Parameters.AddWithValue(
                        "@MemberID", memberID.Value);

                    command.ExecuteNonQuery();
                }
            }

            TempData["ProfileSuccess"] = "密碼修改成功！";

            return RedirectToAction("Profile");
        }

    }
}

