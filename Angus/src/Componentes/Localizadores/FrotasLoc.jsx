//Atualizacoes:
//2026.12.16 - Criado a partir do CursosLoc (rota firenet/frotas, so as frotas ativas), para os veiculos do CT-e.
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

const pesquisaVazia = { FRO_CODIGO: '', FRO_PLACA: '', FRO_DESCRICAO: '', FRO_STATUS: 'A' };

function FrotasLoc(props) {
    const { logout } = useContext(AuthContext);
    const { listagem, carregando, carregarMais, final, listar, erro } = useListagem('firenet/frotas', 'FrotasLoc listar', logout);
    const { pesquisa, setPesquisa, carregarPesquisa, gravarPesquisa } = usePesquisaSalva('FrotasLoc', pesquisaVazia);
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
        <PettModal show={props.showModal} size="lg" position="top" title="Localizar Frotas..." onHide={cancelar}>
            <div className="row g-1">
                <PettFieldText size="col-2 mb-1" label="CÓDIGO" name="FRO_CODIGO" value={pesquisa.FRO_CODIGO} set={setPesquisa} onKeyDown={(e) => localizarKeyDown(e)} keyfilter="int"/>
                <PettFieldText size="col-3 mb-1" label="PLACA" name="FRO_PLACA" value={pesquisa.FRO_PLACA} set={setPesquisa} onKeyDown={(e) => localizarKeyDown(e)} upper/>
                <PettFieldText size="col-7 mb-1" label="DESCRIÇÃO" name="FRO_DESCRICAO" value={pesquisa.FRO_DESCRICAO} set={setPesquisa} onKeyDown={(e) => localizarKeyDown(e)}/>
                <div className="col-12">
                    <div className="box shadow-sm">
                        <PettButton caption="Filtrar" icone="search" click={hPesquisar} />
                        <PettButton caption="Limpar" icone="reset" click={reset} />
                    </div>
                </div>
            </div>

            <PettGrid className="mt-4" listagem={listagem} rowSelect={onRowSelect}>
                <PettColumn field="FRO_CODIGO" header="Código" sortable></PettColumn>
                <PettColumn field="FRO_PLACA" header="Placa" sortable></PettColumn>
                <PettColumn field="FRO_DESCRICAO" header="Descrição" sortable></PettColumn>
                <PettColumn field="FRO_TIPOVEICULO" header="Tipo" sortable></PettColumn>
            </PettGrid>
            <Sentinela onIntersect={() => carregarMais('listar', pesquisa)} carregando={carregando} final={final} length={listagem.length} erro={erro} />

            <PettModal.Footer>
                <PettButton caption="Cancelar" icone="cancel" click={cancelar} />
            </PettModal.Footer>
        </PettModal>
    </>
}

export default FrotasLoc;
