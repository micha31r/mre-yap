import httpx, logging, os
from collections.abc import Mapping
from uuid import UUID


logger = logging.getLogger(__name__)


def record_metric(
    name: str,
    tags: Mapping[str, str | float],
    account_id: UUID | None = None,
    user_agent: str | None = None,
) -> None:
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
        "tags": tags,

        # Telemetry only keeps a hash of it.
        "visitor": None if account_id is None else str(account_id),

        # Telemetry skips the item if it is a bot's, and does not keep it.
        "user_agent": user_agent,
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
