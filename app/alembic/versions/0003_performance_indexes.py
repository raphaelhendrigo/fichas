"""performance indexes

Revision ID: 0003_performance_indexes
Revises: 0002_templates_versioning
Create Date: 2026-05-07
"""

from alembic import op


revision = "0003_performance_indexes"
down_revision = "0002_templates_versioning"
branch_labels = None
depends_on = None


def upgrade() -> None:
    op.create_index("ix_processes_created_at", "processes", ["created_at"], unique=False)
    op.create_index("ix_fichas_created_at", "fichas", ["created_at"], unique=False)
    op.create_index("ix_fichas_status_created_at", "fichas", ["status", "created_at"], unique=False)
    op.create_index("ix_fichas_template_status", "fichas", ["template_id", "status"], unique=False)

    bind = op.get_bind()
    if bind.dialect.name != "postgresql":
        return

    op.execute("CREATE EXTENSION IF NOT EXISTS pg_trgm")
    op.create_index(
        "ix_processes_process_key_trgm",
        "processes",
        ["process_key"],
        unique=False,
        postgresql_using="gin",
        postgresql_ops={"process_key": "gin_trgm_ops"},
    )
    op.create_index(
        "ix_processes_tc_numero_trgm",
        "processes",
        ["tc_numero"],
        unique=False,
        postgresql_using="gin",
        postgresql_ops={"tc_numero": "gin_trgm_ops"},
    )
    op.create_index(
        "ix_processes_interessado_trgm",
        "processes",
        ["interessado"],
        unique=False,
        postgresql_using="gin",
        postgresql_ops={"interessado": "gin_trgm_ops"},
    )
    op.create_index(
        "ix_processes_assunto_trgm",
        "processes",
        ["assunto"],
        unique=False,
        postgresql_using="gin",
        postgresql_ops={"assunto": "gin_trgm_ops"},
    )
    op.create_index(
        "ix_processes_procedencia_trgm",
        "processes",
        ["procedencia"],
        unique=False,
        postgresql_using="gin",
        postgresql_ops={"procedencia": "gin_trgm_ops"},
    )
    op.create_index(
        "ix_processes_reparticao_trgm",
        "processes",
        ["reparticao"],
        unique=False,
        postgresql_using="gin",
        postgresql_ops={"reparticao": "gin_trgm_ops"},
    )
    op.create_index(
        "ix_fichas_indexador_trgm",
        "fichas",
        ["indexador"],
        unique=False,
        postgresql_using="gin",
        postgresql_ops={"indexador": "gin_trgm_ops"},
    )


def downgrade() -> None:
    bind = op.get_bind()
    if bind.dialect.name == "postgresql":
        op.drop_index("ix_fichas_indexador_trgm", table_name="fichas")
        op.drop_index("ix_processes_reparticao_trgm", table_name="processes")
        op.drop_index("ix_processes_procedencia_trgm", table_name="processes")
        op.drop_index("ix_processes_assunto_trgm", table_name="processes")
        op.drop_index("ix_processes_interessado_trgm", table_name="processes")
        op.drop_index("ix_processes_tc_numero_trgm", table_name="processes")
        op.drop_index("ix_processes_process_key_trgm", table_name="processes")

    op.drop_index("ix_fichas_template_status", table_name="fichas")
    op.drop_index("ix_fichas_status_created_at", table_name="fichas")
    op.drop_index("ix_fichas_created_at", table_name="fichas")
    op.drop_index("ix_processes_created_at", table_name="processes")
