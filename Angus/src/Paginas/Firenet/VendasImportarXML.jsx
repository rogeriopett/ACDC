//Atualizacoes:
//2026.12.07 - Criado: importar arquivo XML de NF-e no pedido de venda (FormVendasImportarXML do Firenet, ops xmlabrir, xmlassociar,
//             xmlcadastrar e xmlatualizar de firenet/vendas). O arquivo vem do computador do usuario e vai junto em cada op.
//2026.12.17 - Badge do Bootstrap (span com className="badge") trocado pelo PettBadge.
import { useContext, useEffect, useState } from 'react';

import { PettBadge } from 'pett-componentes';
import { PettButton } from 'pett-componentes';
import { PettColumn } from 'pett-componentes';
import { PettFieldText } from 'pett-componentes';
import { PettGrid } from 'pett-componentes';
import { PettIf } from 'pett-componentes';
import { PettMensagem } from 'pett-componentes';
import { PettModal } from 'pett-componentes';

import Api from '../../Api';
import { AuthContext } from '../../Contextos/Auth';
import ProdutosLoc from '../../Componentes/Localizadores/ProdutosLoc';
import { formatarMoeda, tratarCatch } from '../../Funcoes';

// props: showModal, arquivo (File do XML), venda (VED_CODIGO), onCloseModal(dados, aviso): dados = venda atualizada (op xmlatualizar)
// ou null; aviso = mensagem do Phill.
function VendasImportarXML(props) {
    const { showModal, arquivo, venda, onCloseModal } = props;
    const { logout, empresaSelecionada } = useContext(AuthContext);
    const [ xml, setXml ] = useState(null);             // { EMITENTE, CNPJ, IE, FORNECEDOR, FOR_NOME, MENSAGENS, ITENS }
    const [ selecionado, setSelecionado ] = useState(null);
    const [ showProdutosLoc, setShowProdutosLoc ] = useState(false);

    // chama a op com o arquivo; erro vai para o tratarCatch e devolve null.
    async function chamar(op, campos = {}, espera = 'Lendo o arquivo XML...') {
        PettMensagem.carregando('Processando...', espera);
        try {
            const formData = new FormData();
            formData.set('op', op);
            formData.set('empresa', empresaSelecionada.value);
            formData.set('VED_CODIGO', venda);
            for (const c in campos) formData.set(c, campos[c] ?? '');
            formData.append('ARQUIVO', arquivo, arquivo.name);
            const response = await Api.post('firenet/vendas', formData);
            PettMensagem.fechar();
            if (response.data.erro === 'S') throw response;
            return response.data;
        } catch (error) {
            PettMensagem.fechar();
            tratarCatch('VendasImportarXML ' + op, error, logout);
            return null;
        }
    }

    function mostrar(dados) {
        setXml(dados.msg);
        setSelecionado(prev => prev ? (dados.msg.ITENS ?? []).find(i => i.SEQUENCIA === prev.SEQUENCIA) ?? null : null);
        const mensagens = dados.msg.MENSAGENS ?? [];
        if (mensagens.length > 0) PettMensagem.info('Importar XML', mensagens.join('\n'));
    }

    useEffect(() => {
        if (!showModal || !arquivo) return;
        setXml(null);
        setSelecionado(null);
        (async () => {
            const r = await chamar('xmlabrir');
            if (r) mostrar(r); else onCloseModal(null);   // emitente diferente do pedido ou XML invalido: fecha, como no Firenet.
        })();
        //eslint-disable-next-line
    }, [showModal, arquivo]);

    async function produtosLocClose(data) {
        setShowProdutosLoc(false);
        if (data.LOC !== true) return;
        const confirmou = await PettMensagem.confirmar('Informar o produto local?',
            'Associar o código do fornecedor (' + selecionado.CODIGO + ') ao produto ' + data.PRO_NOME + '?');
        if (!confirmou) return;
        const r = await chamar('xmlassociar', { SEQUENCIA: selecionado.SEQUENCIA, PRO_CODIGO: data.PRO_CODIGO }, 'Associando o produto...');
        if (r) mostrar(r);
    }

    async function cadastrar(todos) {
        const confirmou = await PettMensagem.confirmar('Cadastrar produtos?', todos
            ? 'Deseja cadastrar todos os produtos faltantes no sistema?'
            : 'Deseja cadastrar o produto selecionado (' + selecionado.NOME + ')?');
        if (!confirmou) return;
        const r = await chamar('xmlcadastrar', todos ? { TODOS: 'S' } : { SEQUENCIA: selecionado.SEQUENCIA }, 'Cadastrando os produtos...');
        if (r) mostrar(r);
    }

    async function atualizar() {
        const confirmou = await PettMensagem.confirmar('Atualizar o pedido?', 'Atualizar o pedido conforme o XML?');
        if (!confirmou) return;
        const r = await chamar('xmlatualizar', {}, 'Atualizando o pedido...');
        if (r) onCloseModal(r.msg, r.aviso);
    }

    const itens = xml?.ITENS ?? [];
    const semProduto = itens.some(i => !i.CODIGOLOCAL);
    const badge = (ok, texto) => <PettBadge variant={ok ? 'green' : 'red'} contador={false}>{texto}</PettBadge>;

    return <>
        <PettModal show={showModal} title="Importar arquivo XML" fechar={false} size="xl">
            <PettIf condicional={!!xml}>
                <div className="row g-1 mb-1">
                    <PettFieldText size="col-lg-6 col-12" label="ARQUIVO" name="ARQUIVO" value={arquivo?.name ?? ''} readOnly disabled/>
                    <PettFieldText size="col-lg-6 col-12" label="EMITENTE" name="EMITENTE" value={xml?.EMITENTE ?? ''} readOnly disabled/>
                </div>
                <div className="row g-1 mb-1">
                    <PettFieldText size="col-lg-3 col-6" label="CNPJ" name="CNPJ" value={xml?.CNPJ ?? ''} readOnly disabled/>
                    <PettFieldText size="col-lg-3 col-6" label="IE" name="IE" value={xml?.IE ?? ''} readOnly disabled/>
                    <PettFieldText size="col-lg-6 col-12" label="FORNECEDOR" name="FOR_NOME" value={xml ? xml.FORNECEDOR + ' - ' + xml.FOR_NOME : ''} readOnly disabled/>
                </div>

                <div className="d-flex flex-wrap gap-1 my-2">
                    <PettButton caption="Informar produto local" icone="search" click={() => setShowProdutosLoc(true)} disabled={!selecionado || selecionado.CODIGOLOCAL > 0}/>
                    <PettButton caption="Cadastrar produto selecionado" icone="plus" click={() => cadastrar(false)} disabled={!selecionado || selecionado.CODIGOLOCAL > 0}/>
                    <PettButton caption="Cadastrar todos os produtos" icone="plus" click={() => cadastrar(true)} disabled={!semProduto}/>
                </div>

                <PettGrid listagem={itens} rowSelect={(row) => setSelecionado(row)}>
                    <PettColumn field="SEQUENCIA" header="Item" align="right" alignHeader="right"></PettColumn>
                    <PettColumn field="CODIGO" header="Código Forn."></PettColumn>
                    <PettColumn field="NOME" header="Produto"></PettColumn>
                    <PettColumn field="UNIDADE" header="Un."></PettColumn>
                    <PettColumn field="QUANTIDADE" header="Quantidade" align="right" alignHeader="right"></PettColumn>
                    <PettColumn field="VALORUNIT" header="Valor Unit." body={(row) => formatarMoeda(row, 'VALORUNIT')} align="right" alignHeader="right"></PettColumn>
                    <PettColumn field="VALORTOTAL" header="Valor Total" body={(row) => formatarMoeda(row, 'VALORTOTAL')} align="right" alignHeader="right"></PettColumn>
                    <PettColumn field="CODIGOLOCAL" header="Produto Local" body={(row) => badge(row.CODIGOLOCAL > 0, row.CODIGOLOCAL > 0 ? row.CODIGOLOCAL + ' - ' + row.PRO_NOME : 'NÃO ENCONTRADO')}></PettColumn>
                    <PettColumn field="TEMNOPEDIDO" header="No Pedido" body={(row) => badge(row.TEMNOPEDIDO === 'S', row.TEMNOPEDIDO === 'S' ? 'SIM' : 'NÃO')} align="center" alignHeader="center"></PettColumn>
                </PettGrid>
                <div className="small mt-2">
                    {selecionado ? 'Selecionado: item ' + selecionado.SEQUENCIA + ' - ' + selecionado.NOME + '. ' : ''}
                    Itens sem produto local não entram no pedido.
                </div>
            </PettIf>

            <PettModal.Footer>
                <div className="w-100 d-flex justify-content-end gap-1">
                    <PettButton caption="Atualizar pedido conforme XML" icone="checkmark" click={atualizar} disabled={!xml || itens.length === 0}/>
                    <PettButton caption="Fechar" icone="cancel" click={() => onCloseModal(null)}/>
                </div>
            </PettModal.Footer>
        </PettModal>

        <ProdutosLoc showModal={showProdutosLoc} onCloseModal={produtosLocClose}/>
    </>
}

export default VendasImportarXML;
