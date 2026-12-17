//Atualizacoes:
//2026.12.04 - Lista quando o modal abre (useEffect no showModal); antes listava ao montar a tela, mesmo com o modal fechado.
//2026.12.17 - Badges do Bootstrap (span com className="badge") trocados pelo PettBadge.
//2026.12.17 - Abre com a ultima pesquisa do usuario e grava a pesquisa ao filtrar e ao limpar (usePesquisaSalva, tabela SQLS).
import { useContext, useEffect } from 'react';

import { PettBadge } from 'pett-componentes';
import { PettButton } from 'pett-componentes';
import { PettColumn } from 'pett-componentes';
import { PettFieldText } from 'pett-componentes';
import { PettGrid } from 'pett-componentes';
import { PettModal } from 'pett-componentes';

import { AuthContext } from '../../Contextos/Auth';
import { useListagem } from '../../Hooks/useListagem';
import { usePesquisaSalva } from '../../Hooks/usePesquisaSalva';
import Sentinela from '../Sentinela';

function NaturezasLoc(props) {
    const { logout } = useContext(AuthContext);
    const { listagem, carregando, carregarMais, final, listar, erro } = useListagem('firenet/naturezas', 'NaturezasLoc listar', logout);
    const { pesquisa, setPesquisa, carregarPesquisa, gravarPesquisa } = usePesquisaSalva('NaturezasLoc', { NAT_CODIGO: '', NAT_DESCRICAO: '' });
    // grava a pesquisa (ultima pesquisa do usuario, SQLS) e lista.
    const pesquisar = () => { gravarPesquisa(pesquisa); listar(pesquisa, true); };
    
    // Handlers que chamam os métodos do Hook passando contexto local
    const hPesquisar = () => { pesquisar(); }

    useEffect(() => {
        // lista so quando o modal abre (montado na tela, ele ficava fechado e listava a toa).
        if (props.showModal) listar(carregarPesquisa(), true);
        //eslint-disable-next-line
    },[props.showModal]);

    function reset() {
        const pesquisaVazia = { NAT_CODIGO: '', NAT_DESCRICAO: '' };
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

    function selecionar(item) {
        props.onCloseModal({ LOC: true, ...item });
    }

    const onRowSelect = (item) => {
        selecionar(item);
    };

    const bodyEntradaSaida = (rowData) => {
        return <>
            <PettIf condicional={rowData.NAT_ENTRADASAIDA==='S'}>
                <PettBadge variant="green">SAIDA</PettBadge>
            </PettIf>
            <PettIf condicional={rowData.NAT_ENTRADASAIDA==='E'}>
                <PettBadge variant="blue">ENTRADA</PettBadge>
            </PettIf>
        </>
    }

    const bodyMovEstoque = (rowData) => {
        return <>
            <PettIf condicional={rowData.NAT_MOVIMENTAESTOQUE==='S'}>
                <PettBadge variant="green">SIM</PettBadge>
            </PettIf>
            <PettIf condicional={rowData.NAT_MOVIMENTAESTOQUE==='N'}>
                <PettBadge variant="red">NÃO</PettBadge>
            </PettIf>
        </>
    }

    const bodyMovFinanceiro = (rowData) => {
        return <>
            <PettIf condicional={rowData.NAT_MOVIMENTAFINANCEIRO==='S'}>
                <PettBadge variant="green">SIM</PettBadge>
            </PettIf>
            <PettIf condicional={rowData.NAT_MOVIMENTAFINANCEIRO==='N'}>
                <PettBadge variant="red">NÃO</PettBadge>
            </PettIf>
        </>
    }

    const bodyDescricao = (rowData) => {
        return <>
            <span className="text-wrap">{rowData.NAT_DESCRICAO}</span>
        </>
    }

    return <>
        <PettModal show={props.showModal} size="lg" position="top" title="Localizar Naturezas de Operação..." onHide={cancelar}>
            <div className="row g-1">
                <PettFieldText size="col-2 mb-1" label="CÓDIGO" name="NAT_CODIGO" value={pesquisa.NAT_CODIGO} set={setPesquisa} onKeyDown={(e) => localizarKeyDown(e)} keyfilter="int"/>
                <PettFieldText size="col-10 mb-1" label="DESCRIÇÃO" name="NAT_DESCRICAO" value={pesquisa.NAT_DESCRICAO} set={setPesquisa} onKeyDown={(e) => localizarKeyDown(e)}/>
                <div className="col-12">
                    <div className="box shadow-sm">
                        <PettButton caption="Filtrar" icone="search" click={hPesquisar} />
                        <PettButton caption="Limpar" icone="reset" click={reset} />
                    </div>
                </div>
            </div>

            <PettGrid className="mt-4" listagem={listagem} rowSelect={onRowSelect}>
                <PettColumn field="NAT_CODIGO" header="Código" sortable></PettColumn>
                <PettColumn field="NAT_DESCRICAO" header="Descrição" body={bodyDescricao} sortable></PettColumn>
                <PettColumn field="NAT_ENTRADASAIDA" header="E/S" body={bodyEntradaSaida} align="center" alignHeader="center" sortable></PettColumn>
                <PettColumn field="NAT_MOVIMENTAESTOQUE" header="Mov.Est." body={bodyMovEstoque} align="center" alignHeader="center" sortable></PettColumn>
                <PettColumn field="NAT_MOVIMENTAFINANCEIRO" header="Mov.Fin." body={bodyMovFinanceiro} align="center" alignHeader="center" sortable></PettColumn>
            </PettGrid>
            <Sentinela onIntersect={() => carregarMais('listar', pesquisa)} carregando={carregando} final={final} length={listagem.length} erro={erro} />

            <PettModal.Footer>
                <PettButton caption="Cancelar" icone="cancel" click={cancelar} />
            </PettModal.Footer>
        </PettModal>
    </>
}

export default NaturezasLoc;