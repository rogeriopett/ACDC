//Atualizacoes:
//2026.12.02 - Criado a partir do FormAssuntosLoc do Firenet (modelos de e-mail).
//2026.12.04 - Lista quando o modal abre (useEffect no showModal); antes listava ao montar a tela, mesmo com o modal fechado.
//2026.12.17 - Abre com a ultima pesquisa do usuario e grava a pesquisa ao filtrar e ao limpar (usePesquisaSalva, tabela SQLS).
import { useContext, useEffect } from 'react';

import { PettButton } from 'pett-componentes';
import { PettColumn } from 'pett-componentes';
import { PettFieldText } from 'pett-componentes';
import { PettGrid } from 'pett-componentes';
import { PettModal } from 'pett-componentes';

import { AuthContext } from '../../Contextos/Auth';
import { useListagem } from '../../Hooks/useListagem';
import { usePesquisaSalva } from '../../Hooks/usePesquisaSalva';
import Sentinela from '../Sentinela';
import { formatarAtivoInativo } from '../../Funcoes';

const pesquisaVazia = { ASS_CODIGO: '', ASS_DESCRICAO: '', ASS_STATUS: 'A' };

function AssuntosLoc(props) {
    const { logout } = useContext(AuthContext);
    const { listagem, carregando, carregarMais, final, listar, erro } = useListagem('firenet/assuntos', 'AssuntosLoc listar', logout);
    const { pesquisa, setPesquisa, carregarPesquisa, gravarPesquisa } = usePesquisaSalva('AssuntosLoc', pesquisaVazia);
    // grava a pesquisa (ultima pesquisa do usuario, SQLS) e lista.
    const pesquisar = () => { gravarPesquisa(pesquisa); listar(pesquisa, true); };

    useEffect(() => {
        // lista so quando o modal abre (montado na tela, ele ficava fechado e listava a toa).
        if (props.showModal) listar(carregarPesquisa(), true);
        //eslint-disable-next-line
    },[props.showModal]);

    function reset() {
        setPesquisa(pesquisaVazia);
        gravarPesquisa(pesquisaVazia);
        listar(pesquisaVazia, true);
    };

    const localizarKeyDown = (e) => {
        if (e.keyCode === 13) pesquisar();
    };

    const cancelar = () => props.onCloseModal({ LOC: false });

    return <>
        <PettModal show={props.showModal} size="lg" position="top" title="Localizar Assuntos..." onHide={cancelar}>
            <div className="row g-1">
                <PettFieldText size="col-2 mb-1" label="CÓDIGO" name="ASS_CODIGO" value={pesquisa.ASS_CODIGO} set={setPesquisa} onKeyDown={localizarKeyDown} keyfilter="int"/>
                <PettFieldText size="col-10 mb-1" label="DESCRIÇÃO" name="ASS_DESCRICAO" value={pesquisa.ASS_DESCRICAO} set={setPesquisa} onKeyDown={localizarKeyDown}/>
                <div className="col-12">
                    <div className="box shadow-sm">
                        <PettButton caption="Filtrar" icone="search" click={() => pesquisar()} />
                        <PettButton caption="Limpar" icone="reset" click={reset} />
                    </div>
                </div>
            </div>

            <PettGrid className="mt-4" listagem={listagem} rowSelect={(item) => props.onCloseModal({ LOC: true, ...item })}>
                <PettColumn field="ASS_CODIGO" header="Código" sortable></PettColumn>
                <PettColumn field="ASS_DESCRICAO" header="Descrição" sortable></PettColumn>
                <PettColumn field="ASS_HTML" header="HTML" sortable align="center" alignHeader="center"></PettColumn>
                <PettColumn field="ASS_STATUS" header="Status" body={(rowData) => formatarAtivoInativo(rowData,'ASS_STATUS')} sortable align="center" alignHeader="center"></PettColumn>
            </PettGrid>
            <Sentinela onIntersect={() => carregarMais('listar', pesquisa)} carregando={carregando} final={final} length={listagem.length} erro={erro} />

            <PettModal.Footer>
                <PettButton caption="Cancelar" icone="cancel" click={cancelar} />
            </PettModal.Footer>
        </PettModal>
    </>
}

export default AssuntosLoc;
