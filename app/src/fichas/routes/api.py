from __future__ import annotations

from datetime import date
from typing import Any, Annotated

from fastapi import APIRouter, Depends, HTTPException, Request, status
from sqlalchemy.orm import Session

from fichas.audit import model_to_dict
from fichas.auth import get_current_user
from fichas.db import get_db
from fichas.schemas import FichaOut, ProcessForm, ProcessOut
from fichas.services.fichas_service import list_fichas
from fichas.services.processos_service import create_process, get_process, list_processes, update_process
from fichas.services.templates_service import list_templates
from fichas.settings import settings

router = APIRouter()


def query_int(request: Request, name: str, default: int, minimum: int = 1, maximum: int | None = None) -> int:
    raw = request.query_params.get(name)
    try:
        value = int(raw) if raw not in (None, "") else default
    except ValueError:
        value = default
    value = max(minimum, value)
    if maximum is not None:
        value = min(value, maximum)
    return value


@router.get("/processos", response_model=dict[str, Any])
def api_list_processes(
    request: Request,
    db: Annotated[Session, Depends(get_db)],
    user: Annotated[object, Depends(get_current_user)],
):
    page = query_int(request, "page", 1)
    page_size = query_int(request, "page_size", settings.PAGINATION_PAGE_SIZE, maximum=settings.PAGINATION_MAX_PAGE_SIZE)
    filters = {
        "numero": request.query_params.get("numero"),
        "ano": request.query_params.get("ano"),
        "interessado": request.query_params.get("interessado"),
        "assunto": request.query_params.get("assunto"),
    }
    items, total = list_processes(db, filters, page, page_size)
    return {
        "items": [ProcessOut.model_validate(item).model_dump() for item in items],
        "total": total,
        "page": page,
        "page_size": page_size,
    }


@router.post("/processos", response_model=ProcessOut)
def api_create_process(
    payload: ProcessForm,
    db: Annotated[Session, Depends(get_db)],
    user: Annotated[object, Depends(get_current_user)],
):
    process = create_process(db, payload.model_dump(), user)
    return ProcessOut.model_validate(process)


@router.get("/processos/{process_id}", response_model=ProcessOut)
def api_get_process(
    process_id: str,
    db: Annotated[Session, Depends(get_db)],
    user: Annotated[object, Depends(get_current_user)],
):
    process = get_process(db, process_id)
    if not process:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Processo nao encontrado")
    return ProcessOut.model_validate(process)


@router.patch("/processos/{process_id}", response_model=ProcessOut)
def api_update_process(
    process_id: str,
    payload: ProcessForm,
    db: Annotated[Session, Depends(get_db)],
    user: Annotated[object, Depends(get_current_user)],
):
    process = get_process(db, process_id)
    if not process:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Processo nao encontrado")
    process = update_process(db, process, payload.model_dump(), user)
    return ProcessOut.model_validate(process)


@router.get("/fichas", response_model=dict[str, Any])
def api_list_fichas(
    request: Request,
    db: Annotated[Session, Depends(get_db)],
    user: Annotated[object, Depends(get_current_user)],
):
    page = query_int(request, "page", 1)
    page_size = query_int(request, "page_size", settings.PAGINATION_PAGE_SIZE, maximum=settings.PAGINATION_MAX_PAGE_SIZE)
    data_inicio = request.query_params.get("data_inicio")
    data_fim = request.query_params.get("data_fim")
    filters = {
        "q": request.query_params.get("q"),
        "numero": request.query_params.get("numero"),
        "ano": request.query_params.get("ano"),
        "interessado": request.query_params.get("interessado"),
        "assunto": request.query_params.get("assunto"),
        "template_id": request.query_params.get("template_id"),
        "status": request.query_params.get("status"),
        "data_inicio": None,
        "data_fim": None,
    }
    if data_inicio:
        try:
            filters["data_inicio"] = date.fromisoformat(data_inicio)
        except ValueError:
            pass
    if data_fim:
        try:
            filters["data_fim"] = date.fromisoformat(data_fim)
        except ValueError:
            pass
    items, total = list_fichas(db, filters, page, page_size)
    return {
        "items": [FichaOut.model_validate(item).model_dump() for item in items],
        "total": total,
        "page": page,
        "page_size": page_size,
    }


@router.get("/templates", response_model=list[dict[str, Any]])
def api_list_templates(
    db: Annotated[Session, Depends(get_db)],
    user: Annotated[object, Depends(get_current_user)],
):
    templates = list_templates(db)
    return [model_to_dict(template) for template in templates]
