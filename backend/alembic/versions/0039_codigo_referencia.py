"""codigo de referencia nos cadastros de estrutura

Revision ID: 0039_codigo_referencia
Revises: 0038_drop_cost_centers
Create Date: 2026-12-02

"""

from alembic import op
import sqlalchemy as sa


revision = "0039_codigo_referencia"
down_revision = "0038_drop_cost_centers"
branch_labels = None
depends_on = None

_TABLES = ("jobs", "categories", "units", "teams", "journeys", "norms", "reasons")


def upgrade() -> None:
    for table in _TABLES:
        op.add_column(table, sa.Column("codigo_referencia", sa.String(length=64), nullable=True))
        op.create_index(f"ix_{table}_codigo_referencia", table, ["tenant_id", "codigo_referencia"], unique=True)
    op.add_column("category_values", sa.Column("codigo_referencia", sa.String(length=64), nullable=True))
    op.create_index(
        "ix_category_values_codigo_referencia",
        "category_values",
        ["category_id", "codigo_referencia"],
        unique=True,
    )


def downgrade() -> None:
    op.drop_index("ix_category_values_codigo_referencia", table_name="category_values")
    op.drop_column("category_values", "codigo_referencia")
    for table in reversed(_TABLES):
        op.drop_index(f"ix_{table}_codigo_referencia", table_name=table)
        op.drop_column(table, "codigo_referencia")
