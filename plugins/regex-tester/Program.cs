using System;
using System.Collections.Generic;
using System.Text.Json;
using System.Text.Json.Nodes;
using System.Text.RegularExpressions;

string GetInfoJson(long id)
{
    return $$"""{"jsonrpc":"2.0","result":{"name":"regex-tester","description":"Test regular expressions: match, find all matches, or replace patterns","version":"1.0.0","parameters_schema":{"type":"object","properties":{"action":{"type":"string","enum":["match","find_all","replace"],"description":"match: test if pattern matches. find_all: find all matches. replace: replace matches"},"pattern":{"type":"string","description":"The regular expression pattern"},"input":{"type":"string","description":"The text to test against"},"replacement":{"type":"string","description":"Replacement string (for replace action). Supports $1, $2 capture group references"},"flags":{"type":"string","description":"Regex flags: i=ignore case, m=multiline, s=singleline (default: none)"}},"required":["action","pattern","input"]}},"id":{{id}}}""";
}

RegexOptions ParseFlags(string? flags)
{
    var options = RegexOptions.None;
    if (flags == null) return options;
    foreach (var c in flags)
    {
        switch (c)
        {
            case 'i': options |= RegexOptions.IgnoreCase; break;
            case 'm': options |= RegexOptions.Multiline; break;
            case 's': options |= RegexOptions.Singleline; break;
        }
    }
    return options;
}

string EscapeJsonString(string s)
{
    return JsonSerializer.Serialize(s)[1..^1]; // strip surrounding quotes
}

while (true)
{
    var line = Console.ReadLine();
    if (line == null) break;
    line = line.Trim();
    if (line.Length == 0) continue;

    JsonNode? root;
    try
    {
        root = JsonNode.Parse(line);
    }
    catch
    {
        continue;
    }

    if (root == null) continue;

    var method = root["method"]?.GetValue<string>() ?? "";
    var id = root["id"]?.GetValue<long>() ?? 0;

    if (method == "info")
    {
        Console.WriteLine(GetInfoJson(id));
        Console.Out.Flush();
        continue;
    }

    if (method == "shutdown")
    {
        Console.WriteLine($"{{\"jsonrpc\":\"2.0\",\"result\":null,\"id\":{id}}}");
        Console.Out.Flush();
        Environment.Exit(0);
    }

    if (method == "execute")
    {
        var paramsNode = root["params"];
        var action = paramsNode?["action"]?.GetValue<string>() ?? "";
        var pattern = paramsNode?["pattern"]?.GetValue<string>() ?? "";
        var input = paramsNode?["input"]?.GetValue<string>() ?? "";
        var replacement = paramsNode?["replacement"]?.GetValue<string>() ?? "";
        var flags = paramsNode?["flags"]?.GetValue<string>();

        var options = ParseFlags(flags);
        string output;
        bool success;
        string metadata;

        try
        {
            var regex = new Regex(pattern, options, TimeSpan.FromMilliseconds(5000));

            if (action == "match")
            {
                var m = regex.Match(input);
                if (m.Success)
                {
                    var groups = new List<string>();
                    var groupsJson = new List<string>();
                    for (int i = 1; i < m.Groups.Count; i++)
                    {
                        groups.Add($"  {i}: \"{m.Groups[i].Value}\"");
                        groupsJson.Add($"\"{EscapeJsonString(m.Groups[i].Value)}\"");
                    }

                    var end = m.Index + m.Length;
                    output = $"Match found: \\\"{EscapeJsonString(m.Value)}\\\" at position {m.Index}-{end}";
                    if (groups.Count > 0)
                    {
                        output += "\\nGroups:\\n" + string.Join("\\n", groups);
                    }
                    success = true;
                    metadata = $"{{\"matched\":true,\"match\":\"{EscapeJsonString(m.Value)}\",\"start\":{m.Index},\"end\":{end},\"groups\":[{string.Join(",", groupsJson)}]}}";
                }
                else
                {
                    output = "No match found";
                    success = true;
                    metadata = "{\"matched\":false}";
                }
            }
            else if (action == "find_all")
            {
                var matches = regex.Matches(input);
                if (matches.Count == 0)
                {
                    output = "No matches found";
                    success = true;
                    metadata = "{\"count\":0,\"matches\":[]}";
                }
                else
                {
                    var lines = new List<string>();
                    var matchesJson = new List<string>();
                    lines.Add($"{matches.Count} match{(matches.Count != 1 ? "es" : "")} found:");
                    for (int i = 0; i < matches.Count; i++)
                    {
                        var m = matches[i];
                        var end = m.Index + m.Length;
                        lines.Add($"  {i + 1}. \\\"{EscapeJsonString(m.Value)}\\\" at {m.Index}-{end}");
                        matchesJson.Add($"{{\"match\":\"{EscapeJsonString(m.Value)}\",\"start\":{m.Index},\"end\":{end}}}");
                    }
                    output = string.Join("\\n", lines);
                    success = true;
                    metadata = $"{{\"count\":{matches.Count},\"matches\":[{string.Join(",", matchesJson)}]}}";
                }
            }
            else if (action == "replace")
            {
                var result = regex.Replace(input, replacement);
                var count = regex.Matches(input).Count;
                output = $"Result: \\\"{EscapeJsonString(result)}\\\"\\nReplacements: {count}";
                success = true;
                metadata = $"{{\"result\":\"{EscapeJsonString(result)}\",\"replacements\":{count}}}";
            }
            else
            {
                output = $"Error: unknown action '{EscapeJsonString(action)}'";
                success = false;
                metadata = "null";
            }
        }
        catch (RegexMatchTimeoutException)
        {
            output = "Error: regex execution timed out (possible ReDoS)";
            success = false;
            metadata = "null";
        }
        catch (ArgumentException ex)
        {
            output = $"Error: invalid regex pattern - {EscapeJsonString(ex.Message)}";
            success = false;
            metadata = "null";
        }

        var successStr = success ? "true" : "false";
        Console.WriteLine($"{{\"jsonrpc\":\"2.0\",\"result\":{{\"output\":\"{output}\",\"success\":{successStr},\"metadata\":{metadata}}},\"id\":{id}}}");
        Console.Out.Flush();
        continue;
    }

    // Unknown method
    Console.WriteLine($"{{\"jsonrpc\":\"2.0\",\"error\":{{\"code\":-32601,\"message\":\"Method not found\"}},\"id\":{id}}}");
    Console.Out.Flush();
}
