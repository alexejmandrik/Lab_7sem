
package main

import (
	"bytes"
	"encoding/json"
	"fmt"
	"io"
	"net/http"
)

const serverURL = "http://localhost:5031/rpc"

type Request struct {
	JSONRPC string `json:"jsonrpc"`
	Method  string `json:"method"`
	Params  any    `json:"params"`
	ID      any    `json:"id,omitempty"`
}

type Response struct {
	JSONRPC string          `json:"jsonrpc"`
	Result  json.RawMessage `json:"result"`
	Error   *RPCError       `json:"error"`
	ID      json.RawMessage `json:"id"`
}

type RPCError struct {
	Code    int    `json:"code"`
	Message string `json:"message"`
}

func sendRequest(method string, params any, id int) {
	request := Request{
		JSONRPC: "2.0",
		Method:  method,
		Params:  params,
		ID:      id,
	}

	send(request)
}

func send(request any) {
	data, err := json.Marshal(request)

	if err != nil {
		fmt.Println("Ошибка создания JSON:", err)
		return
	}

	response, err := http.Post(
		serverURL,
		"application/json",
		bytes.NewBuffer(data),
	)

	if err != nil {
		fmt.Println("Ошибка соединения:", err)
		return
	}

	defer response.Body.Close()

	body, err := io.ReadAll(response.Body)

	if err != nil {
		fmt.Println("Ошибка чтения ответа:", err)
		return
	}

	fmt.Println("Запрос:")
	fmt.Println(string(data))

	fmt.Println("Ответ:")

	if len(body) == 0 {
		fmt.Println("(пустой ответ)")
	} else {
		var pretty bytes.Buffer

		if json.Indent(&pretty, body, "", "    ") == nil {
			fmt.Println(pretty.String())
		} else {
			fmt.Println(string(body))
		}
	}

	fmt.Println("--------------------------------")
}

func main() {
	fmt.Println("===== JSON-RPC CLIENT =====")
	fmt.Println()

	fmt.Println("1. SUM (позиционные параметры)")
	sendRequest("SUM", []float64{10, 5}, 1)

	fmt.Println("2. SUB (именованные параметры)")
	sendRequest("SUB", map[string]float64{
		"x": 20,
		"y": 7,
	}, 2)

	fmt.Println("3. MUL")
	sendRequest("MUL", []float64{6, 4}, 3)

	fmt.Println("4. DIV")
	sendRequest("DIV", []float64{20, 4}, 4)

	fmt.Println("5. DIV (деление на ноль)")
	sendRequest("DIV", []float64{10, 0}, 5)

	fmt.Println("6. FACT")
	sendRequest("FACT", []int{5}, 6)

	fmt.Println("7. FACT (переполнение)")
	sendRequest("FACT", []int{13}, 7)

	fmt.Println("8. UNKNOWN")
	sendRequest("UNKNOWN", []float64{1, 2}, 8)

	fmt.Println("9. BATCH REQUEST")

	batch := []Request{
		{
			JSONRPC: "2.0",
			Method:  "SUM",
			Params:  []float64{10, 20},
			ID:      9,
		},
		{
			JSONRPC: "2.0",
			Method:  "MUL",
			Params: map[string]float64{
				"x": 5,
				"y": 6,
			},
			ID: 10,
		},
		{
			JSONRPC: "2.0",
			Method:  "FACT",
			Params:  []int{6},
			ID:      11,
		},
		{
			JSONRPC: "2.0",
			Method:  "DIV",
			Params:  []float64{10, 0},
			ID:      12,
		},
	}

	send(batch)

	fmt.Println("===== END =====")
}
