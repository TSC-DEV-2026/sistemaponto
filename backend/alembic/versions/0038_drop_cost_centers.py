"""remove tabela e vigencias legado de centro de custo

Revision ID: 0038_drop_cost_centers
Revises: 0037_sessions
Create Date: 2026-12-02

"""

from alembic import op
import sqlalchemy as sa


revision = "0038_drop_cost_centers"
down_revision = "0037_sessions"
branch_labels = None
depends_on = None


def upgrade() -> None:
    bind = op.get_bind()
    # Vigência ainda apontando para a linha antiga em cost_centers → valor de categoria pelo nome.
    bind.execute(
        sa.text(
            """
            UPDATE employee_vigencies AS vigency
            SET kind = 'category',
                reference_id = value.id,
                category_id = value.category_id
            FROM cost_centers AS center
            JOIN category_values AS value
              ON value.tenant_id = center.tenant_id
             AND value.name = center.name
            WHERE vigency.kind = 'cost_center'
              AND vigency.tenant_id = center.tenant_id
              AND vigency.reference_id = center.id
            """
        )
    )
    # Já aponta para category_values (fachada antiga criava valor, não a tabela).
    bind.execute(
        sa.text(
            """
            UPDATE employee_vigencies AS vigency
            SET kind = 'category',
                category_id = value.category_id
            FROM category_values AS value
            WHERE vigency.kind = 'cost_center'
              AND vigency.tenant_id = value.tenant_id
              AND vigency.reference_id = value.id
            """
        )
    )
    bind.execute(sa.text("UPDATE employee_vigencies SET kind = 'category' WHERE kind IN ('classification', 'group')"))
    bind.execute(sa.text("DELETE FROM employee_vigencies WHERE kind = 'cost_center'"))
    op.drop_table("cost_centers")


def downgrade() -> None:
    op.create_table(
        "cost_centers",
        sa.Column("id", sa.BigInteger(), sa.Identity(), primary_key=True),
        sa.Column("tenant_id", sa.BigInteger(), sa.ForeignKey("tenants.id", ondelete="CASCADE"), nullable=False),
        sa.Column("name", sa.String(length=255), nullable=False),
        sa.UniqueConstraint("tenant_id", "name", name="uq_cost_center_tenant_name"),
    )
    op.create_index("ix_cost_centers_id", "cost_centers", ["id"])
    op.create_index("ix_cost_centers_tenant_id", "cost_centers", ["tenant_id"])
