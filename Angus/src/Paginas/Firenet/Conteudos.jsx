//Atualizacoes:
//2026.12.15 - Criado a partir do FormConteudos do Firenet (rota firenet/conteudos do Phill): conteudos dados em uma data do
//             calendario da turma. Clique na linha edita.
import { useContext, useEffect, useState } from 'react';

import { PettButton } from 'pett-componentes';
import { PettColumn } from 'pett-componentes';
import { PettFieldTextArea } from 'pett-componentes';
import { PettGrid } from 'pett-componentes';
import { PettMensagem } from 'pett-componentes';
import { PettModal } from 'pett-componentes';

import Api from '../../Api';
import { AuthContext } from '../../Contextos/Auth';
import { formatarDataStr2, tratarCatch } from '../../Funcoes';

const conteudoVazio = { CTO_CODIGO: '', CTO_CONTEUDO: '' };

// props: showModal, calendario (CAL_CODIGO), titulo, onCloseModal(alterou).
function Conteudos(props) {
    const { logout, empresaSelecionada } = useContext(AuthContext);
    const [ lista, setLista ] = useState([]);
    const [ conteudo, setConteudo ] = useState(conteudoVazio);
    const [ alterou, setAlterou ] = useState(false);

    useEffect(() => {
        if (props.showModal && props.calendario) {
            setConteudo(conteudoVazio);
            executar('listar', {}, false);
        }
        //eslint-disable-next-line
    },[props.showModal, props.calendario]);

    async function executar(op, campos, gravou = true) {
        const formData = new FormData();
        formData.set('op', op);
        formData.set('empresa', empresaSelecionada.value);
        formData.set('CAL_CODIGO', props.calendario);
        Object.keys(campos).forEach((key) => formData.set(key, campos[key] ?? ''));
        try {
            const response = await Api.post('firenet/conteudos', formData);
            if (response.data.erro === 'S') throw response;
            setLista(response.data.msg);
            if (gravou) {
                setAlterou(true);
                setConteudo(conteudoVazio);
            }
        } catch (error) {
            tratarCatch('Conteudos '+op, error, logout);
        }
    }

    function salvar() {
        if (conteudo.CTO_CODIGO) executar('atualizar', conteudo);
        else executar('inserir', { CTO_CONTEUDO: conteudo.CTO_CONTEUDO });
    }

    async function excluir() {
        if (await PettMensagem.confirmar('Excluir conteúdo', 'Confirma a exclusão deste conteúdo?'))
            executar('excluir', { CTO_CODIGO: conteudo.CTO_CODIGO });
    }

    function sair() {
        props.onCloseModal(alterou);
        setAlterou(false);
        setLista([]);
    }

    return <>
        <PettModal show={props.showModal} size="lg" position="top" title={props.titulo ?? 'Conteúdos'} onHide={sair}>
            <div className="row g-1 mb-1">
                <PettFieldTextArea size="col-12" label={conteudo.CTO_CODIGO ? 'CONTEÚDO (ALTERANDO)' : 'NOVO CONTEÚDO'} name="CTO_CONTEUDO" value={conteudo.CTO_CONTEUDO} set={setConteudo} rows="5"/>
            </div>
            <div className="box shadow-sm">
                <PettButton caption={conteudo.CTO_CODIGO ? 'Salvar' : 'Incluir'} icone="checkmark" click={salvar} disabled={!conteudo.CTO_CONTEUDO?.trim()}/>
                <PettButton caption="Excluir"  icone="minus"  click={excluir} condicional={!!conteudo.CTO_CODIGO}/>
                <PettButton caption="Cancelar" icone="cancel" click={() => setConteudo(conteudoVazio)} condicional={!!conteudo.CTO_CODIGO}/>
            </div>
            <PettGrid className="mt-3" listagem={lista} rowSelect={(item) => setConteudo({ CTO_CODIGO: item.CTO_CODIGO, CTO_CONTEUDO: item.CTO_CONTEUDO ?? '' })} emptyMessage="Nenhum conteúdo nesta data.">
                <PettColumn field="CTO_CONTEUDO" header="Conteúdo" body={(rowData) => <span style={{ whiteSpace: 'pre-wrap' }}>{rowData.CTO_CONTEUDO}</span>}></PettColumn>
                <PettColumn field="CTO_DTATUALIZACAO" header="Atualizado em" body={(rowData) => formatarDataStr2(rowData,'CTO_DTATUALIZACAO')} align="center" alignHeader="center"></PettColumn>
                <PettColumn field="CTO_USUARIO" header="Por"></PettColumn>
            </PettGrid>
            <PettModal.Footer>
                <PettButton caption="Fechar" icone="cancel" click={sair}/>
            </PettModal.Footer>
        </PettModal>
    </>
}

export default Conteudos;
