import httpx, logging, os
from collections.abc import Mapping
from uuid import UUID


logger = logging.getLogger(__name__)

# Telemetry deletes the items after this.
LIFESPAN_DAYS = 90


def record_metric(name: str, account_id: UUID, tags: Mapping[str, str | float]) -> None:
    """
    Add an item to the telemetry service, if TELEMETRY_URL and
    TELEMETRY_SERVICE_KEY are set. A failure is logged and never fails the request.
    """
    url = os.environ.get("TELEMETRY_URL")
    service_key = os.environ.get("TELEMETRY_SERVICE_KEY")

    if not url or not service_key:
        return

    item = {
        "name": name,

        # Telemetry only keeps a hash of it.
        "visitor": str(account_id),
        "tags": tags,
        "lifespan": LIFESPAN_DAYS,
    }
    headers = {"Authorization": f"Bearer {service_key}"}

    try:
        response = httpx.post(
            f"{url.rstrip('/')}/v1/items",
            json={"items": [item]},
            headers=headers,
            timeout=5,
        )
        response.raise_for_status()
    except httpx.HTTPError as error:
        logger.warning("The metric %s was not recorded: %s", name, error)
