import os
import unittest
from app import app


class DemoApiTests(unittest.TestCase):
    def setUp(self):
        self.client = app.test_client()

    def test_healthz_returns_ok(self):
        res = self.client.get("/healthz")
        self.assertEqual(res.status_code, 200)
        self.assertEqual(res.get_json()["status"], "ok")

    def test_readyz_respects_env_flag(self):
        os.environ["APP_READY"] = "true"
        self.assertEqual(self.client.get("/readyz").status_code, 200)
        os.environ["APP_READY"] = "false"
        self.assertEqual(self.client.get("/readyz").status_code, 503)
        os.environ["APP_READY"] = "true"

    def test_unidades_and_prometheus_metrics(self):
        res = self.client.get("/api/unidades")
        self.assertEqual(res.status_code, 200)
        self.assertGreaterEqual(len(res.get_json()), 2)

        m = self.client.get("/metrics")
        self.assertEqual(m.status_code, 200)
        text = m.get_data(as_text=True)
        self.assertIn("demo_api_requests_total", text)
        self.assertIn("demo_api_uptime_seconds", text)


if __name__ == "__main__":
    unittest.main()
