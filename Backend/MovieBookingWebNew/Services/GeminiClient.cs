using System.Net;
using System.Net.Http.Json;
using System.Text.Json;
using System.Text.Json.Nodes;

namespace MovieBookingWeb.Services
{
    // 呼叫 Google Gemini API
    public class GeminiClient
    {
        private const string BaseUrl = "https://generativelanguage.googleapis.com/v1beta/models/";

        private readonly HttpClient _http;
        private readonly IConfiguration _configuration;
        private readonly string _contentRoot;

        public GeminiClient(HttpClient http, IConfiguration configuration, IWebHostEnvironment environment)
        {
            _http = http;
            _configuration = configuration;
            _contentRoot = environment.ContentRootPath;
        }

        // 金鑰：雲端用環境變數 Gemini__ApiKey；本機用專案外的文字檔
        private string? ApiKey
        {
            get
            {
                string? key = _configuration["Gemini:ApiKey"];
                string? file = _configuration["Gemini:ApiKeyFile"];

                if (string.IsNullOrWhiteSpace(key) && file != null)
                {
                    string path = Path.GetFullPath(file, _contentRoot);
                    key = File.Exists(path) ? File.ReadAllText(path) : null;
                }

                return string.IsNullOrWhiteSpace(key) ? null : key.Trim();
            }
        }

        public bool IsConfigured => ApiKey != null;

        // 文字轉向量（一次多筆，節省免費額度）
        public async Task<List<float[]>> EmbedAsync(IReadOnlyList<string> texts)
        {
            string model = _configuration["Gemini:EmbeddingModel"]!;

            var result = await PostAsync($"{model}:batchEmbedContents", new
            {
                requests = texts.Select(text => new
                {
                    model = "models/" + model,
                    content = new { parts = new[] { new { text } } },
                    outputDimensionality = 768
                })
            });

            return result["embeddings"]!.AsArray()
                .Select(e => e!["values"]!.AsArray().Select(v => v!.GetValue<float>()).ToArray())
                .ToList();
        }

        // 產生 JSON 格式的回答
        public async Task<JsonNode> GenerateJsonAsync(string instruction, string prompt)
        {
            string model = _configuration["Gemini:ChatModel"]!;

            var result = await PostAsync($"{model}:generateContent", new
            {
                systemInstruction = new { parts = new[] { new { text = instruction } } },
                contents = new[] { new { role = "user", parts = new[] { new { text = prompt } } } },
                generationConfig = new { responseMimeType = "application/json" }
            });

            string? text = result["candidates"]?[0]?["content"]?["parts"]?[0]?["text"]?.GetValue<string>();

            return JsonNode.Parse(text ?? throw new JsonException("模型沒有回傳內容"))!;
        }

        private async Task<JsonNode> PostAsync(string path, object body)
        {
            HttpResponseMessage response;

            // Google 暫時忙線（503）時，等一下再試，最多重試 2 次
            for (int attempt = 1; ; attempt++)
            {
                // 同一個 HttpRequestMessage 不能重送，每次要重建
                using var request = new HttpRequestMessage(HttpMethod.Post, BaseUrl + path)
                {
                    Content = JsonContent.Create(body)
                };
                request.Headers.Add("x-goog-api-key", ApiKey);

                response = await _http.SendAsync(request);

                if (response.StatusCode != HttpStatusCode.ServiceUnavailable || attempt == 3)
                {
                    break;
                }

                response.Dispose();
                await Task.Delay(TimeSpan.FromSeconds(attempt));
            }

            using var _ = response;

            if (!response.IsSuccessStatusCode)
            {
                string detail = await response.Content.ReadAsStringAsync();
                throw new HttpRequestException(
                    $"Gemini {(int)response.StatusCode}: {detail}", null, response.StatusCode);
            }

            return (await response.Content.ReadFromJsonAsync<JsonNode>())!;
        }
    }
}
