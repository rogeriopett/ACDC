//Atualizacoes:
//2026.12.08 - Criado a partir do FormProdutosCodigos do Firenet: codigos do produto nos fornecedores (ops codigos, inserircodigo,
//             atualizarcodigo e excluircodigo de firenet/produtos). Clique na linha para editar; Novo limpa o formulario.
import { useContext, useEffect, useState } from 'react';

import { PettButton } from 'pett-componentes';
import { PettColumn } from 'pett-componentes';
import { PettFieldLoc } from 'pett-componentes';
import { PettFieldText } from 'pett-componentes';
import { PettGrid } from 'pett-componentes';
import { PettMensagem } from 'pett-componentes';
import { PettModal } from 'pett-componentes';

import Api from '../../Api';
import { AuthContext } from '../../Contextos/Auth';
import { useLocalizar, FORNECEDORES } from '../../Hooks/useLocalizar';
import FornecedoresLoc from '../../Componentes/Localizadores/FornecedoresLoc';
import { formatarDataStr2, tratarCatch } from '../../Funcoes';

const mapaFornecedor = { PCO_FORNECEDOR: 'FOR_CODIGO', FOR_NOME: 'FOR_NOME' };
const vazio = { PCO_CODIGO: '', PCO_FORNECEDOR: '', FOR_NOME: '', PCO_CODIGOFORNECEDOR: '' };

function ProdutosCodigos(props) {
    const { produto, showModal, onCloseModal } = props;
    const { logout, empresaSelecionada } = useContext(AuthContext);
    const { localizar, selecionar } = useLocalizar();
    const [ codigos, setCodigos ] = useState([]);
    const [ registro, setRegistro ] = useState(vazio);
    const [ showFornecedoresLoc, setShowFornecedoresLoc ] = useState(false);

    useEffect(() => {
        if (showModal && produto?.PRO_CODIGO) {
            setCodigos([]);
            setRegistro(vazio);
            executar('codigos', {});
        }
    }, [showModal, produto?.PRO_CODIGO]);

    // as ops devolvem a lista atualizada.
    async function executar(op, campos) {
        const formData = new FormData();
        formData.set('op', op);
        formData.set('empresa', empresaSelecionada.value);
        formData.set('PRO_CODIGO', produto.PRO_CODIGO);
        Object.entries(campos).forEach(([ campo, valor ]) => formData.set(campo, valor ?? ''));
        try {
            const response = await Api.post('firenet/produtos', formData);
            if (response.data.erro === 'S') throw response;
            setCodigos(response.data.msg ?? []);
            return true;
        } catch (error) {
            tratarCatch('ProdutosCodigos ' + op, error, logout);
            return false;
        }
    }

    async function salvar() {
        const campos = { PCO_FORNECEDOR: registro.PCO_FORNECEDOR, PCO_CODIGOFORNECEDOR: registro.PCO_CODIGOFORNECEDOR };
        const ok = registro.PCO_CODIGO
            ? await executar('atualizarcodigo', { ...campos, PCO_CODIGO: registro.PCO_CODIGO })
            : await executar('inserircodigo', campos);
        if (ok) setRegistro(vazio);
    }

    async function excluir() {
        const confirmou = await PettMensagem.confirmar('Excluir o código?', registro.PCO_CODIGOFORNECEDOR + ' - ' + registro.FOR_NOME);
        if (confirmou && await executar('excluircodigo', { PCO_CODIGO: registro.PCO_CODIGO })) setRegistro(vazio);
    }

    const editar = (linha) => setRegistro({
        PCO_CODIGO: linha.PCO_CODIGO, PCO_FORNECEDOR: String(linha.PCO_FORNECEDOR ?? ''), FOR_NOME: linha.FOR_NOME ?? '', PCO_CODIGOFORNECEDOR: linha.PCO_CODIGOFORNECEDOR ?? '',
    });

    return <>
        <PettModal show={showModal} title="Códigos nos Fornecedores" size="lg" position="top" fechar={false}>
            <div className="row g-1 mb-2">
                <div className="col-12">Produto: <strong>{produto?.PRO_CODIGO} - {produto?.PRO_NOME}</strong></div>
            </div>
            <div className="row g-1 mb-1">
                <PettFieldLoc size="col-lg-2 col-4" label="FORNECEDOR" name="PCO_FORNECEDOR" value={registro.PCO_FORNECEDOR} set={setRegistro} keyfilter="int" onClick={() => setShowFornecedoresLoc(true)} onBlur={(e) => localizar(FORNECEDORES, e.target.value, setRegistro, mapaFornecedor)}/>
                <PettFieldText size="col-lg-6 col-8" label="NOME FORNECEDOR" name="FOR_NOME" value={registro.FOR_NOME} readOnly disabled/>
                <PettFieldText size="col-lg-4 col-12" label="CÓDIGO NO FORNECEDOR" name="PCO_CODIGOFORNECEDOR" value={registro.PCO_CODIGOFORNECEDOR} set={setRegistro} length={20}/>
            </div>
            <div className="d-flex justify-content-end gap-1 mb-3">
                <PettButton caption={registro.PCO_CODIGO ? 'Salvar Alteração' : 'Incluir'} icone="checkmark" click={salvar}/>
                <PettButton caption="Excluir" icone="trash_can" click={excluir} condicional={!!registro.PCO_CODIGO}/>
                <PettButton caption="Novo" icone="plus" click={() => setRegistro(vazio)} condicional={!!registro.PCO_CODIGO}/>
            </div>

            <PettGrid listagem={codigos} rowSelect={editar}>
                <PettColumn field="PCO_FORNECEDOR" header="Fornecedor" align="right" alignHeader="right"></PettColumn>
                <PettColumn field="FOR_NOME" header="Nome"></PettColumn>
                <PettColumn field="PCO_CODIGOFORNECEDOR" header="Código no Fornecedor"></PettColumn>
                <PettColumn field="PCO_DTATUALIZACAO" header="Dt. Atualização" body={(rowData) => formatarDataStr2(rowData, 'PCO_DTATUALIZACAO')} align="center" alignHeader="center"></PettColumn>
                <PettColumn field="PCO_USUARIO" header="Usuário"></PettColumn>
            </PettGrid>

            <PettModal.Footer>
                <div className="w-100 d-flex justify-content-end">
                    <PettButton caption="Fechar" icone="cancel" click={() => onCloseModal()}/>
                </div>
            </PettModal.Footer>
        </PettModal>

        <FornecedoresLoc showModal={showFornecedoresLoc} onCloseModal={(data) => { selecionar(data, setRegistro, mapaFornecedor); setShowFornecedoresLoc(false); }}/>
    </>
}

export default ProdutosCodigos;
