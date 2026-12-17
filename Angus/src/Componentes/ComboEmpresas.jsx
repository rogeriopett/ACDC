//Atualizacoes:
//2026.12.16 - Troca de empresa sem window.location.reload: as rotas remontam pela key (App.jsx) e a tela volta para o início.
//2026.12.16 - Opções com o nome curto da empresa (nomecurto) antes da razão social.
//2026.12.17 - Opções só com o nome curto (sem ele, a razão social), em ordem alfabética.
import { useContext } from "react";
import { useNavigate } from "react-router-dom";

import { PettFieldDrop } from "pett-componentes";

import { AuthContext } from "../Contextos/Auth";

function ComboEmpresas() {
    const { empresaSelecionada, usuario, setarEmpresa } = useContext(AuthContext);
    const navigate = useNavigate();

    function clickEmpresa(e) {
        // 'e' já virá como o valor selecionado (ex: o código da empresa)
        const novaEmpresa = usuario.empresas.find(item => item.value === e);

        if (novaEmpresa && novaEmpresa.value !== empresaSelecionada?.value) {
            setarEmpresa(novaEmpresa);
            // as telas remontam pela key das rotas (App.jsx) e buscam os dados da nova empresa;
            // volta para o início porque a tela aberta pode ser de um registro da empresa anterior (/nfes/:id).
            navigate('/');
        }
    }

    // só o nome curto (EMP_NOMECURTO); sem ele, a razão social. Em ordem alfabética.
    const opcoes = (usuario?.empresas || [])
        .map(item => ({ value: item.value, label: item.nomecurto || item.label }))
        .sort((a, b) => a.label.localeCompare(b.label, 'pt-BR'));

    return <>
        <div className="row g-0 mb-2">
            <PettFieldDrop size="col-12" label="EMPRESA ATIVA" name="EMPRESAS" value={empresaSelecionada?.value || ''} options={opcoes} onChange={(e) => clickEmpresa(e.value)}/>
        </div>
    </>
}

export default ComboEmpresas;
