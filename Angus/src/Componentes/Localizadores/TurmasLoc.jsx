//Atualizacoes:
//2026.12.16 - Criado a partir do CursosLoc (rota firenet/turmas, so as turmas abertas), para o cadastro de Matriculas.
//2026.12.16 - Prop todas: lista tambem as turmas baixadas (relatorios de matriculas).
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
import { formatarDataStr2 } from '../../Funcoes';

const pesquisaInicial = { TUR_CODIGO: '', TUR_DESCRICAO: '', VEN_NOME: '', TUR_STATUS: 'A' };

// props: showModal, onCloseModal e todas (abertas e baixadas; sem ela, so as abertas).
function TurmasLoc(props) {
    const pesquisaVazia = { ...pesquisaInicial, TUR_STATUS: props.todas ? '' : 'A' };
    const { logout } = useContext(AuthContext);
    const { listagem, carregando, carregarMais, final, listar, erro } = useListagem('firenet/turmas', 'TurmasLoc listar', logout);
    const { pesquisa, setPesquisa, carregarPesquisa, gravarPesquisa } = usePesquisaSalva('TurmasLoc', pesquisaVazia, ['TUR_STATUS']);
    // grava a pesquisa (ultima pesquisa do usuario, SQLS) e lista.
    const pesquisar = () => { gravarPesquisa(pesquisa); listar(pesquisa, true); };

    const hPesquisar = () => { pesquisar(); }

    useEffect(() => {
        // lista so quando o modal abre.
        if (props.showModal) listar(carregarPesquisa(), true);
        //eslint-disable-next-line
    },[props.showModal]);

    function reset() {
        setPesquisa(pesquisaVazia);
        gravarPesquisa(pesquisaVazia);
        listar(pesquisaVazia, true);
    };

    const localizarKeyDown = (e) => {
        if (e.keyCode === 13) {
            pesquisar();
        }
    }

    function cancelar() {
        props.onCloseModal({ LOC: false });
    }

    const onRowSelect = (item) => {
        props.onCloseModal({ LOC: true, ...item });
    };

    return <>
        <PettModal show={props.showModal} size="lg" position="top" title="Localizar Turmas..." onHide={cancelar}>
            <div className="row g-1">
                <PettFieldText size="col-2 mb-1" label="CÓDIGO" name="TUR_CODIGO" value={pesquisa.TUR_CODIGO} set={setPesquisa} onKeyDown={(e) => localizarKeyDown(e)} keyfilter="int"/>
                <PettFieldText size="col-6 mb-1" label="DESCRIÇÃO" name="TUR_DESCRICAO" value={pesquisa.TUR_DESCRICAO} set={setPesquisa} onKeyDown={(e) => localizarKeyDown(e)}/>
                <PettFieldText size="col-4 mb-1" label="PROFESSOR" name="VEN_NOME" value={pesquisa.VEN_NOME} set={setPesquisa} onKeyDown={(e) => localizarKeyDown(e)}/>
                <div className="col-12">
                    <div className="box shadow-sm">
                        <PettButton caption="Filtrar" icone="search" click={hPesquisar} />
                        <PettButton caption="Limpar" icone="reset" click={reset} />
                    </div>
                </div>
            </div>

            <PettGrid className="mt-4" listagem={listagem} rowSelect={onRowSelect}>
                <PettColumn field="TUR_CODIGO" header="Código" sortable></PettColumn>
                <PettColumn field="TUR_DESCRICAO" header="Descrição" sortable></PettColumn>
                <PettColumn field="VEN_NOME" header="Professor" sortable></PettColumn>
                <PettColumn field="TUR_DTINICIO" header="Início" body={(rowData) => formatarDataStr2(rowData,'TUR_DTINICIO')} sortable align="center" alignHeader="center"></PettColumn>
            </PettGrid>
            <Sentinela onIntersect={() => carregarMais('listar', pesquisa)} carregando={carregando} final={final} length={listagem.length} erro={erro} />

            <PettModal.Footer>
                <PettButton caption="Cancelar" icone="cancel" click={cancelar} />
            </PettModal.Footer>
        </PettModal>
    </>
}

export default TurmasLoc;
