"""Load test LOCAL kiểu ramp-up cho backend ReShare (chạy trên Firebase Emulator, KHÔNG bắn vào Render).

Mỗi user ảo = 1 người dùng thật: Admin Kho mở Web Admin (xem tồn kho, mở form xuất kho, xem dashboard)
hoặc khách xem trang chủ (điểm nhận, chiến dịch). Giữa 2 thao tác nghỉ 1–3 giây như người thật.
Số user tăng theo bậc để thấy lúc nào thời gian phản hồi bắt đầu tăng.

Chạy (thư mục backend, backend local ở http://127.0.0.1:3100, đã chạy seed-local.cjs):
  locust -f loadtest/locustfile.py --host http://127.0.0.1:3100
"""
import itertools
import json
import os
import random
import time

from locust import HttpUser, LoadTestShape, between, events, task

AUTH = os.environ.get("FIREBASE_AUTH_EMULATOR_HOST", "127.0.0.1:9099")
PASSWORD = "LoadTest-Emulator-2026"  # chỉ tồn tại trong Auth Emulator (xem common.cjs)
STAFF = [(f"lt-staff-{n:02d}@reshare.test", f"wh_lt_{(n - 1) // 3 + 1:02d}") for n in range(1, 10)]
_next_staff = itertools.cycle(STAFF)
CATEGORIES = ["", "books", "clothing", "household"]


class WebAdminUser(HttpUser):
    """Admin Kho dùng Web Admin. Phần lớn là đọc, giống cách dùng thật."""

    weight = 3
    wait_time = between(1, 3)

    def on_start(self):
        email, self.warehouse = next(_next_staff)
        res = self.client.post(
            f"http://{AUTH}/identitytoolkit.googleapis.com/v1/accounts:signInWithPassword?key=fake-api-key",
            json={"email": email, "password": PASSWORD, "returnSecureToken": True},
            name="(đăng nhập Auth Emulator)",
        )
        self.headers = {"Authorization": f"Bearer {res.json()['idToken']}"}

    @task(4)
    def inventory(self):
        category = random.choice(CATEGORIES)
        query = f"warehouseId={self.warehouse}&limit=25" + (f"&category={category}" if category else "")
        self.client.get(f"/v1/admin/inventory?{query}", headers=self.headers, name="GET /v1/admin/inventory")

    @task(2)
    def distribution_options(self):
        self.client.get(f"/v1/admin/distribution/options?warehouseId={self.warehouse}",
                        headers=self.headers, name="GET /v1/admin/distribution/options")

    @task(1)
    def dashboard(self):
        self.client.get(f"/v1/admin/dashboard/metrics?warehouseId={self.warehouse}",
                        headers=self.headers, name="GET /v1/admin/dashboard/metrics")


class VisitorUser(HttpUser):
    """Khách xem trang chủ: điểm nhận đồ và chiến dịch (không cần đăng nhập)."""

    weight = 1
    wait_time = between(1, 3)

    @task(1)
    def hubs(self):
        self.client.get("/v1/public/hubs", name="GET /v1/public/hubs")

    @task(1)
    def campaigns(self):
        self.client.get("/v1/public/campaigns", name="GET /v1/public/campaigns")


class StepRamp(LoadTestShape):
    """Tăng user theo bậc, mỗi bậc giữ 60 giây: 25 → 50 → 100 → 200 → 300 → 400 → 500."""

    steps = [25, 50, 100, 200, 300, 400, 500]
    step_seconds = 60
    spawn_rate = 25

    def tick(self):
        index = int(self.get_run_time() // self.step_seconds)
        if index >= len(self.steps):
            return None
        return self.steps[index], self.spawn_rate

# Record backend requests by the stage in which they started. Auth is reported
# by Locust separately and does not contribute to the backend stage table.
_run_started = None

@events.test_start.add_listener
def begin_recording(environment, **kwargs):
    global _run_started
    if environment.host != "http://127.0.0.1:3100" or AUTH != "127.0.0.1:9099":
        raise SystemExit("Expected a loopback backend and a loopback Auth Emulator")
    _run_started = time.time()

@events.request.add_listener
def record_request(name, response_time, response, exception, start_time, **kwargs):
    path = os.environ.get("RESHARE_RAMP_REQUESTS")
    if not path or not name.startswith("GET /v1/") or _run_started is None:
        return
    with open(path, "a", encoding="utf-8") as output:
        output.write(json.dumps({
            "stage": int(max(0, start_time - _run_started) // StepRamp.step_seconds),
            "name": name,
            "ms": response_time,
            "status": response.status_code if response is not None else None,
            "error": str(exception) if exception else None,
            "body": response.text if response is not None and response.status_code == 500 else None,
        }) + "\n")
