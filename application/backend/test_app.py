import unittest
from app import app, tasks

class TaskAPITest(unittest.TestCase):
    def setUp(self):
        tasks.clear()
        self.client = app.test_client()

    def test_health_and_crud(self):
        self.assertEqual(self.client.get("/api/health").json["status"], "healthy")
        self.assertEqual(self.client.get("/api/tasks").json, [])
        created = self.client.post("/api/tasks", json={"title": "Ship portfolio"})
        self.assertEqual(created.status_code, 201)
        task_id = created.json["id"]
        path = f"/api/tasks/{task_id}"
        self.assertEqual(self.client.get(path).json["title"], "Ship portfolio")
        self.assertTrue(self.client.put(path, json={"completed": True}).json["completed"])
        self.assertEqual(self.client.delete(path).status_code, 204)
        self.assertEqual(self.client.get(path).status_code, 404)

    def test_invalid_payload(self):
        self.assertEqual(self.client.post("/api/tasks", json={"title": " "}).status_code, 400)
        self.assertEqual(self.client.post("/api/tasks", json=[]).status_code, 400)
        self.assertEqual(self.client.post("/api/tasks", json={"title": "x"*181}).status_code, 400)

if __name__ == "__main__":
    unittest.main()
