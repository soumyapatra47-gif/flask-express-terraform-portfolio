"""In-memory demonstration API; use a database for production."""
from threading import Lock
from uuid import uuid4
from flask import Flask, jsonify, request

app = Flask(__name__)
app.config["MAX_CONTENT_LENGTH"] = 16 * 1024
tasks = {}
lock = Lock()

@app.get("/")
@app.get("/api/info")
def info():
    return jsonify(service="flask-backend", storage="in-memory")

@app.get("/api/health")
def health():
    return jsonify(status="healthy", service="flask-backend")

@app.route("/api/tasks", methods=["GET", "POST"])
def task_collection():
    if request.method == "GET":
        with lock:
            return jsonify(list(tasks.values()))
    payload = request.get_json(silent=True)
    if not isinstance(payload, dict) or not isinstance(payload.get("title"), str):
        return jsonify(error="A title is required"), 400
    title = payload["title"].strip()
    if not 1 <= len(title) <= 180:
        return jsonify(error="Title must be 1–180 characters"), 400
    task = {"id": str(uuid4()), "title": title, "completed": False}
    with lock:
        tasks[task["id"]] = task
    return jsonify(task), 201

@app.route("/api/tasks/<task_id>", methods=["GET", "PUT", "DELETE"])
def task_item(task_id):
    with lock:
        task = tasks.get(task_id)
        if task is None:
            return jsonify(error="Task not found"), 404
        if request.method == "DELETE":
            del tasks[task_id]
            return "", 204
        if request.method == "PUT":
            payload = request.get_json(silent=True)
            if not isinstance(payload, dict) or type(payload.get("completed")) is not bool:
                return jsonify(error="completed must be a Boolean"), 400
            task["completed"] = payload["completed"]
        return jsonify(task)

if __name__ == "__main__":
    app.run(host="0.0.0.0", port=5000)
