//Atualizacoes:
//2026.11.29 - Criado: grade das funcoes do controle de acessos (tela, funcao e chave liga/desliga), usada nos acessos do usuario e nos perfis.
//2026.11.29 - Largura maxima de 800px, centralizada, e coluna Acesso na direita.
import { useMemo, useState } from 'react';

import { PettColumn } from 'pett-componentes';
import { PettFieldSearch } from 'pett-componentes';
import { PettGrid } from 'pett-componentes';
import { PettSwitch } from 'pett-componentes';

// listagem: [{ FUN_CODIGO, FUN_TELA, FUN_DESCRICAO, FUN_ROTA, FUN_OP, ACESSO: 'S'|'N' }]
// alterar(registro, valor): chamado ao ligar/desligar a chave (valor 'S' ou 'N').
function AcessosFuncoes({ listagem, alterar }) {
    const [ filtro, setFiltro ] = useState({ FILTRO: '' });

    const filtrada = useMemo(() => {
        const texto = (filtro.FILTRO || '').toUpperCase();
        if (!texto) return listagem;
        return listagem.filter(registro =>
            (registro.FUN_TELA || '').toUpperCase().includes(texto) ||
            (registro.FUN_DESCRICAO || '').toUpperCase().includes(texto)
        );
    }, [listagem, filtro]);

    const bodyAcesso = (registro) => (
        <div className="d-flex justify-content-center align-items-center">
            <PettSwitch checked={registro.ACESSO==='S'} onChange={(e) => alterar(registro, e.value===true ? 'S' : 'N')} />
        </div>
    );

    return <>
        <div className="mx-auto" style={{ maxWidth: '1000px' }}>
            <div className="row g-1 mb-2">
                <PettFieldSearch size="col-12" name="FILTRO" placeholder="Filtrar por tela ou função" value={filtro.FILTRO} set={setFiltro}/>
            </div>
            <PettGrid className="mb-5" listagem={filtrada} stripedRows emptyMessage="Nenhuma função encontrada.">
                <PettColumn field="FUN_TELA" header="Tela" sortable></PettColumn>
                <PettColumn field="FUN_DESCRICAO" header="Função" sortable></PettColumn>
                <PettColumn field="FUN_ROTA" header="Rota"></PettColumn>
                <PettColumn field="FUN_OP" header="Op"></PettColumn>
                <PettColumn field="ACESSO" header="Acesso" body={bodyAcesso} align="center" alignHeader="center" width={90}></PettColumn>
            </PettGrid>
        </div>
    </>
}

export default AcessosFuncoes;
