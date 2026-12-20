class_name FakeServer
extends Node
## A local HTTP server for the tests: answers GET path with the bytes of routes,
## 404 otherwise. With silent, it accepts connections and never answers, like a
## server that hangs.

var routes := {}  # path -> PackedByteArray
var silent := false
var port := 0
var _server := TCPServer.new()
var _clients : Array[StreamPeerTCP] = []


func start() -> void:
	for p in range(18600, 18700):
		if _server.listen(p, "127.0.0.1") == OK:
			port = p
			return


func url(path : String) -> String:
	return "http://127.0.0.1:%d%s" % [port, path]


func _process(_delta : float) -> void:
	while _server.is_connection_available():
		_clients.append(_server.take_connection())
	for client in _clients.duplicate():
		client.poll()
		if silent or client.get_available_bytes() == 0:
			continue
		var request : String = client.get_utf8_string(client.get_available_bytes())
		var path : String = request.get_slice(" ", 1)
		var body : PackedByteArray = routes.get(path, "not found".to_utf8_buffer())
		var status := "200 OK" if routes.has(path) else "404 Not Found"
		var head := "HTTP/1.1 %s\r\nContent-Length: %d\r\nConnection: close\r\n\r\n" % [status, body.size()]
		client.put_data(head.to_utf8_buffer())
		client.put_data(body)
		client.disconnect_from_host()
		_clients.erase(client)


func _exit_tree() -> void:
	_server.stop()
