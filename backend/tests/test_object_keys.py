from app.core.object_keys import key_belongs_to_tenant


def test_chave_com_prefixo_do_tenant():
    assert key_belongs_to_tenant("12/certificates/abc.jpg", 12) is True
    assert key_belongs_to_tenant("12/certificates/abc.jpg", 99) is False


def test_chaves_legadas_de_marcacao_e_referencia():
    assert key_belongs_to_tenant("marcacoes/2026-01-01/x.jpg", 1) is True
    assert key_belongs_to_tenant("referencias/y.png", 1) is True


def test_chave_perigosa_e_recusada():
    assert key_belongs_to_tenant("../etc/passwd", 1) is False
    assert key_belongs_to_tenant("/12/a.jpg", 12) is False
    assert key_belongs_to_tenant("", 1) is False
