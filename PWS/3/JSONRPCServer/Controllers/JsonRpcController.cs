
using Microsoft.AspNetCore.Mvc;
using System.Text.Json;

namespace JSONRPCServer.Controllers
{
    [ApiController]
    [Route("rpc")]
    public class JsonRpcController : ControllerBase
    {
        [HttpPost]
        public async Task<IActionResult> Process()
        {
            string body;

            using (var reader = new StreamReader(Request.Body))
            {
                body = await reader.ReadToEndAsync();
            }

            JsonDocument document;

            try
            {
                document = JsonDocument.Parse(body);
            }
            catch (JsonException)
            {
                return new JsonResult(Error(null, -32700, "Parse error"));
            }

            using (document)
            {
                JsonElement root = document.RootElement;

                if (root.ValueKind == JsonValueKind.Array)
                {
                    if (root.GetArrayLength() == 0)
                    {
                        return new JsonResult(
                            Error(null, -32600, "Invalid Request"));
                    }

                    var responses = new List<object>();

                    foreach (var item in root.EnumerateArray())
                    {
                        var response = Execute(item);

                        if (response != null)
                            responses.Add(response);
                    }

                    if (responses.Count == 0)
                        return NoContent();

                    return new JsonResult(responses);
                }

                var result = Execute(root);

                if (result == null)
                    return NoContent();

                return new JsonResult(result);
            }
        }

        private object? Execute(JsonElement request)
        {
            if (request.ValueKind != JsonValueKind.Object)
                return Error(null, -32600, "Invalid Request");

            if (!request.TryGetProperty("jsonrpc", out var version) ||
                version.ValueKind != JsonValueKind.String ||
                version.GetString() != "2.0")
            {
                return Error(null, -32600, "Invalid Request");
            }

            if (!request.TryGetProperty("method", out var methodElement) ||
                methodElement.ValueKind != JsonValueKind.String)
            {
                return Error(null, -32600, "Invalid Request");
            }

            string method = methodElement.GetString()!;

            bool hasId = request.TryGetProperty("id", out var id);

            if (hasId &&
                id.ValueKind != JsonValueKind.String &&
                id.ValueKind != JsonValueKind.Number &&
                id.ValueKind != JsonValueKind.Null)
            {
                return Error(null, -32600, "Invalid Request");
            }

            if (!hasId)
            {
                try
                {
                    Invoke(method, request);
                }
                catch
                {
                }

                return null;
            }

            try
            {
                double result = Invoke(method, request);

                return new
                {
                    jsonrpc = "2.0",
                    result = result,
                    id = id.Clone()
                };
            }
            catch (KeyNotFoundException)
            {
                return Error(id, -32601, "Method not found");
            }
            catch (ArgumentException ex)
            {
                return Error(id, -32602, ex.Message);
            }
            catch (DivideByZeroException)
            {
                return Error(id, -32000, "Division by zero");
            }
            catch (OverflowException)
            {
                return Error(id, -32000, "Integer overflow");
            }
            catch
            {
                return Error(id, -32603, "Internal error");
            }
        }

        private double Invoke(string method, JsonElement request)
        {
            if (!request.TryGetProperty("params", out var parameters))
                throw new ArgumentException("Parameters are required");

            double x, y;

            switch (method.ToUpperInvariant())
            {
                case "SUM":
                case "SUB":
                case "MUL":
                case "DIV":

                    if (parameters.ValueKind == JsonValueKind.Array)
                    {
                        if (parameters.GetArrayLength() != 2)
                            throw new ArgumentException("Expected 2 parameters");

                        x = ReadDouble(parameters[0]);
                        y = ReadDouble(parameters[1]);
                    }
                    else if (parameters.ValueKind == JsonValueKind.Object)
                    {
                        if (!parameters.TryGetProperty("x", out var px) ||
                            !parameters.TryGetProperty("y", out var py))
                        {
                            throw new ArgumentException(
                                "Parameters x and y are required");
                        }

                        x = ReadDouble(px);
                        y = ReadDouble(py);
                    }
                    else
                    {
                        throw new ArgumentException("Invalid parameters");
                    }

                    switch (method.ToUpperInvariant())
                    {
                        case "SUM": return x + y;
                        case "SUB": return x - y;
                        case "MUL": return x * y;

                        case "DIV":
                            if (y == 0)
                                throw new DivideByZeroException();

                            return x / y;
                    }

                    break;

                case "FACT":

                    int number;

                    if (parameters.ValueKind == JsonValueKind.Array)
                    {
                        if (parameters.GetArrayLength() != 1)
                            throw new ArgumentException("Expected 1 parameter");

                        number = ReadInt(parameters[0]);
                    }
                    else if (parameters.ValueKind == JsonValueKind.Object)
                    {
                        if (!parameters.TryGetProperty("x", out var px))
                            throw new ArgumentException("Parameter x is required");

                        number = ReadInt(px);
                    }
                    else
                    {
                        throw new ArgumentException("Invalid parameters");
                    }

                    if (number < 0)
                        throw new ArgumentException("Negative number");

                    int factorial = 1;

                    checked
                    {
                        for (int i = 2; i <= number; i++)
                            factorial *= i;
                    }

                    return factorial;

                default:
                    throw new KeyNotFoundException();
            }

            throw new ArgumentException("Invalid parameters");
        }

        private double ReadDouble(JsonElement element)
        {
            if (element.ValueKind != JsonValueKind.Number ||
                !element.TryGetDouble(out double value) ||
                !double.IsFinite(value))
            {
                throw new ArgumentException("Expected a finite number");
            }

            return value;
        }

        private int ReadInt(JsonElement element)
        {
            if (element.ValueKind != JsonValueKind.Number ||
                !element.TryGetInt32(out int value))
            {
                throw new ArgumentException("Expected an integer");
            }

            return value;
        }


        private object Error(JsonElement? id, int code, string message)
        {
            return new
            {
                jsonrpc = "2.0",
                error = new
                {
                    code = code,
                    message = message
                },
                id = id.HasValue
                    ? (object)id.Value.Clone()
                    : null
            };
        }
    }
}
