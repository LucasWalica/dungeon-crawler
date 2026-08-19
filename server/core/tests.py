"""Tests de la app core."""
from django.test import Client, TestCase


class HealthTestCase(TestCase):
    """El endpoint de salud debe responder correctamente."""

    def test_health_ok(self) -> None:
        resp = Client().get("/health/")
        self.assertEqual(resp.status_code, 200)
        data = resp.json()
        self.assertEqual(data["status"], "ok")
        self.assertTrue(data["database"])