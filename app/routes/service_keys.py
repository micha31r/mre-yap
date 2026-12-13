from uuid import UUID

from fastapi import APIRouter, HTTPException
from shared_library.authentication import LoggedInAccountId
from shared_library.database import DatabaseConnection

from app.schemas import GeneratedServiceKey, GenerateServiceKeyRequest, ServiceKeyList
from app.services import service_keys


router = APIRouter()


@router.post("/v1/keys/generate", status_code=201)
def generate_service_key(
    request: GenerateServiceKeyRequest,
    account_id: LoggedInAccountId,
    connection: DatabaseConnection,
) -> GeneratedServiceKey:
    return service_keys.generate_service_key(connection, account_id, request.name)


@router.get("/v1/keys")
def list_service_keys(
    account_id: LoggedInAccountId,
    connection: DatabaseConnection,
) -> ServiceKeyList:
    return ServiceKeyList(keys=service_keys.list_service_keys(connection, account_id))


@router.delete("/v1/keys/{key_id}", status_code=204)
def delete_service_key(
    key_id: UUID,
    account_id: LoggedInAccountId,
    connection: DatabaseConnection,
) -> None:
    if not service_keys.delete_service_key(connection, account_id, key_id):
        raise HTTPException(404, "You have no service key with this ID.")
