//Atualizacoes:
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

function AtividadesLoc(props) {
    const { logout } = useContext(AuthContext);
    const { listagem, carregando, carregarMais, final, listar, erro } = useListagem('firenet/atividades', 'AtividadesLoc listar', logout);
    const { pesquisa, setPesquisa, carregarPesquisa, gravarPesquisa } = usePesquisaSalva('AtividadesLoc', { ATI_CODIGO: '', ATI_DESCRICAO: ''});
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
        const pesquisaVazia = { ATI_CODIGO: '', ATI_DESCRICAO: '' };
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

    return <>
        <PettModal show={props.showModal} size="lg" position="top" title="Localizar Ramo de Atividade..." onHide={cancelar}>
            <div className="row g-1">
                <PettFieldText size="col-2 mb-1" label="CÓDIGO" name="ATI_CODIGO" value={pesquisa.ATI_CODIGO} set={setPesquisa} onKeyDown={(e) => localizarKeyDown(e)} keyfilter="int"/>
                <PettFieldText size="col-10 mb-1" label="DESCRIÇÃO" name="ATI_DESCRICAO" value={pesquisa.ATI_DESCRICAO} set={setPesquisa} onKeyDown={(e) => localizarKeyDown(e)}/>
                <div className="col-12">
                    <div className="box shadow-sm">
                        <PettButton caption="Filtrar" icone="search" click={hPesquisar} />
                        <PettButton caption="Limpar" icone="reset" click={reset} />
                    </div>
                </div>
            </div>

            <PettGrid className="mt-4" listagem={listagem} rowSelect={onRowSelect}>
                <PettColumn field="ATI_CODIGO" header="Código" sortable></PettColumn>
                <PettColumn field="ATI_DESCRICAO" header="Descrição" sortable></PettColumn>
            </PettGrid>
            <Sentinela onIntersect={() => carregarMais('listar', pesquisa)} carregando={carregando} final={final} length={listagem.length} erro={erro} />

            <PettModal.Footer>
                <PettButton caption="Cancelar" icone="cancel" click={cancelar} />
            </PettModal.Footer>
        </PettModal>                    
    </>
}

export default AtividadesLoc;