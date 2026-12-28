from typing import Annotated

from fastapi import APIRouter, BackgroundTasks, Header

from app.authentication import UserAccountId
from app.schemas import AppEvent, SiteEvent
from app.services.metrics import record_metric


router = APIRouter()

# Vercel finds it from the IP address, which goes no further.
Country = Annotated[str | None, Header(alias="X-Vercel-IP-Country")]


@router.post("/v1/app_events", status_code=204)
def add_app_event(
    event: AppEvent,
    account_id: UserAccountId,
    background_tasks: BackgroundTasks,
    country: Country = None,
) -> None:
    tags = event.model_dump(exclude={"name"}, exclude_none=True)

    if country is not None:
        tags["country"] = country

    background_tasks.add_task(record_metric, event.name, tags, account_id)


@router.post("/v1/site_events", status_code=204)
def add_site_event(
    event: SiteEvent,
    background_tasks: BackgroundTasks,
    user_agent: Annotated[str | None, Header()] = None,
) -> None:
    tags = event.model_dump(exclude={"name"}, exclude_none=True)
    background_tasks.add_task(record_metric, event.name, tags, user_agent=user_agent)
