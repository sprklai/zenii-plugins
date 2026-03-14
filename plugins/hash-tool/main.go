package main

import (
	"bufio"
	"crypto/md5"
	"crypto/sha256"
	"crypto/sha512"
	"encoding/hex"
	"encoding/json"
	"fmt"
	"hash"
	"os"
	"strings"
)

type Request struct {
	Jsonrpc string          `json:"jsonrpc"`
	Method  string          `json:"method"`
	Params  json.RawMessage `json:"params"`
	ID      int             `json:"id"`
}

type ExecuteParams struct {
	Action    string `json:"action"`
	Input     string `json:"input"`
	Algorithm string `json:"algorithm"`
}

type Response struct {
	Jsonrpc string      `json:"jsonrpc"`
	Result  interface{} `json:"result,omitempty"`
	Error   interface{} `json:"error,omitempty"`
	ID      int         `json:"id"`
}

func handleInfo() interface{} {
	return map[string]interface{}{
		"name":        "hash-tool",
		"description": "Compute cryptographic hashes (SHA-256, SHA-512, MD5) of text or files",
		"version":     "1.0.0",
		"parameters_schema": map[string]interface{}{
			"type": "object",
			"properties": map[string]interface{}{
				"action": map[string]interface{}{
					"type":        "string",
					"enum":        []string{"hash_text", "hash_file"},
					"description": "hash_text: hash a text string. hash_file: hash file contents at a path",
				},
				"input": map[string]interface{}{
					"type":        "string",
					"description": "The text to hash (for hash_text) or file path (for hash_file)",
				},
				"algorithm": map[string]interface{}{
					"type":        "string",
					"enum":        []string{"sha256", "sha512", "md5"},
					"description": "Hash algorithm (default: sha256)",
				},
			},
			"required": []string{"action", "input"},
		},
	}
}

func getHasher(algorithm string) (hash.Hash, string) {
	switch strings.ToLower(algorithm) {
	case "sha512":
		return sha512.New(), "SHA-512"
	case "md5":
		return md5.New(), "MD5"
	default:
		return sha256.New(), "SHA-256"
	}
}

func handleExecute(raw json.RawMessage) interface{} {
	var params ExecuteParams
	if err := json.Unmarshal(raw, &params); err != nil {
		return map[string]interface{}{
			"output":   "Error: invalid parameters",
			"success":  false,
			"metadata": nil,
		}
	}

	if params.Input == "" {
		return map[string]interface{}{
			"output":   "Error: input parameter is required",
			"success":  false,
			"metadata": nil,
		}
	}

	if params.Algorithm == "" {
		params.Algorithm = "sha256"
	}

	hasher, algoName := getHasher(params.Algorithm)
	var inputSize int

	switch params.Action {
	case "hash_text":
		data := []byte(params.Input)
		hasher.Write(data)
		inputSize = len(data)

	case "hash_file":
		data, err := os.ReadFile(params.Input)
		if err != nil {
			return map[string]interface{}{
				"output":   fmt.Sprintf("Error: %s", err.Error()),
				"success":  false,
				"metadata": nil,
			}
		}
		hasher.Write(data)
		inputSize = len(data)

	default:
		return map[string]interface{}{
			"output":   fmt.Sprintf("Error: unknown action '%s'", params.Action),
			"success":  false,
			"metadata": nil,
		}
	}

	hashHex := hex.EncodeToString(hasher.Sum(nil))

	return map[string]interface{}{
		"output":  fmt.Sprintf("%s: %s", algoName, hashHex),
		"success": true,
		"metadata": map[string]interface{}{
			"algorithm":  params.Algorithm,
			"hash":       hashHex,
			"input_size": inputSize,
		},
	}
}

func main() {
	scanner := bufio.NewScanner(os.Stdin)
	scanner.Buffer(make([]byte, 1024*1024), 1024*1024)

	for scanner.Scan() {
		line := strings.TrimSpace(scanner.Text())
		if line == "" {
			continue
		}

		var req Request
		if err := json.Unmarshal([]byte(line), &req); err != nil {
			continue
		}

		var resp Response
		resp.Jsonrpc = "2.0"
		resp.ID = req.ID

		switch req.Method {
		case "info":
			resp.Result = handleInfo()
		case "execute":
			resp.Result = handleExecute(req.Params)
		case "shutdown":
			resp.Result = nil
			out, _ := json.Marshal(resp)
			fmt.Println(string(out))
			os.Exit(0)
		default:
			resp.Error = map[string]interface{}{
				"code":    -32601,
				"message": "Method not found",
			}
		}

		out, _ := json.Marshal(resp)
		fmt.Println(string(out))
	}
}
