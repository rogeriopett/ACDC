//Atualizacoes:
//2026.12.08 - Criado a partir do FormProdutosComp do Firenet (Alterar Composicao do Produto): itens da composicao (ops composicao,
//             composicaoinserir, composicaoatualizar, composicaoexcluir, composicaoordenar, composicaoprecovenda e composicaoaplicarcusto
//             de firenet/produtos). Clique na linha para editar; ao fechar, oferece o preco de custo pelo custo da composicao.
import { useContext, useEffect, useState } from 'react';

import { PettButton } from 'pett-componentes';
import { PettColumn } from 'pett-componentes';
import { PettFieldDrop } from 'pett-componentes';
import { PettFieldFloat } from 'pett-componentes';
import { PettFieldLoc } from 'pett-componentes';
import { PettFieldText } from 'pett-componentes';
import { PettGrid } from 'pett-componentes';
import { PettMensagem } from 'pett-componentes';
import { PettModal } from 'pett-componentes';

import Api from '../../Api';
import { AuthContext } from '../../Contextos/Auth';
import { useLocalizar, PRODUTOS } from '../../Hooks/useLocalizar';
import ProdutosLoc from '../../Componentes/Localizadores/ProdutosLoc';
import ProdutosComposicaoArvore from './ProdutosComposicaoArvore';
import { selectSimNao } from '../../Combox';
import { formatarMoeda, formatarMoedaStr, tratarCatch } from '../../Funcoes';

const mapaProduto = { PRC_PRODUTOCOMP: 'PRO_CODIGO', PRO_NOME: 'PRO_NOME' };
const vazio = { PRC_CODIGO: '', PRC_PRODUTOCOMP: '', PRO_NOME: '', PRC_QUANTIDADE: '1.0000', PRC_ORDEM: '', PRC_BAIXAR: 'S' };

// props: produto ({ PRO_CODIGO, PRO_NOME }), showModal, onCloseModal(mudou): mudou = true se a composicao ou o produto mudaram.
function ProdutosComposicao(props) {
    const { produto, showModal, onCloseModal } = props;
    const { logout, empresaSelecionada } = useContext(AuthContext);
    const { localizar, selecionar } = useLocalizar();
    const [ dados, setDados ] = useState(null);   // { PRODUTO, ITENS }
    const [ registro, setRegistro ] = useState(vazio);
    const [ mudou, setMudou ] = useState(false);
    const [ showProdutosLoc, setShowProdutosLoc ] = useState(false);
    const [ showArvore, setShowArvore ] = useState(false);

    useEffect(() => {
        if (showModal && produto?.PRO_CODIGO) {
            setDados(null);
            setRegistro(vazio);
            setMudou(false);
            executar('composicao', {});
        }
        //eslint-disable-next-line
    }, [showModal, produto?.PRO_CODIGO]);

    // as ops devolvem { PRODUTO, ITENS }; o composicaoprecovenda devolve { PRECOVENDA }.
    async function executar(op, campos) {
        const formData = new FormData();
        formData.set('op', op);
        formData.set('empresa', empresaSelecionada.value);
        formData.set('PRO_CODIGO', produto.PRO_CODIGO);
        Object.entries(campos).forEach(([ campo, valor ]) => formData.set(campo, valor ?? ''));
        try {
            const response = await Api.post('firenet/produtos', formData);
            if (response.data.erro === 'S') throw response;
            if (response.data.msg?.ITENS) setDados(response.data.msg);
            return response.data;
        } catch (error) {
            tratarCatch('ProdutosComposicao ' + op, error, logout);
            return null;
        }
    }

    async function salvar() {
        const campos = { PRC_QUANTIDADE: registro.PRC_QUANTIDADE, PRC_ORDEM: registro.PRC_ORDEM, PRC_BAIXAR: registro.PRC_BAIXAR };
        const r = registro.PRC_CODIGO
            ? await executar('composicaoatualizar', { ...campos, PRC_CODIGO: registro.PRC_CODIGO })
            : await executar('composicaoinserir', { ...campos, PRC_PRODUTOCOMP: registro.PRC_PRODUTOCOMP });
        if (r) { setRegistro(vazio); setMudou(true); }
    }

    async function excluir() {
        const confirmou = await PettMensagem.confirmar('Excluir o item da composição?', registro.PRC_PRODUTOCOMP + ' - ' + registro.PRO_NOME);
        if (confirmou && await executar('composicaoexcluir', { PRC_CODIGO: registro.PRC_CODIGO })) { setRegistro(vazio); setMudou(true); }
    }

    async function ordenar() {
        const confirmou = await PettMensagem.confirmar('Sugerir ordenação', 'Deseja recriar a ordenação da composição (pelo nome dos produtos)?');
        if (confirmou && await executar('composicaoordenar', {})) setMudou(true);
    }

    async function precoVenda() {
        if (!dados?.ITENS?.length) { PettMensagem.aviso('Ooops!', 'Composição vazia.'); return; }
        const r = await executar('composicaoprecovenda', {});
        if (r) PettMensagem.info('Preço de venda da composição',
            'O preço de venda do produto ' + produto.PRO_NOME + ' é ' + formatarMoedaStr(r.msg.PRECOVENDA) + '.');
    }

    // AlterarComposicaoDoProduto1Click: ao sair, se o custo da composicao for diferente do preco de custo, oferece atualizar.
    async function fechar() {
        let alterou = mudou;
        const p = dados?.PRODUTO;
        if (p && Number(p.PRO_PRECOCUSTOCOMP) > 0 && Number(p.PRO_PRECOCUSTOCOMP).toFixed(4) !== Number(p.PRO_PRECOCUSTO).toFixed(4)) {
            const confirmou = await PettMensagem.confirmar('Atualizar o preço de custo?',
                'O custo da composição (' + formatarMoedaStr(p.PRO_PRECOCUSTOCOMP) + ') é diferente do preço de custo (' + formatarMoedaStr(p.PRO_PRECOCUSTO) +
                '). Deseja atualizar o preço de custo conforme o custo da composição?');
            if (confirmou && await executar('composicaoaplicarcusto', {})) alterou = true;
        }
        onCloseModal(alterou);
    }

    const editar = (linha) => setRegistro({
        PRC_CODIGO: linha.PRC_CODIGO, PRC_PRODUTOCOMP: String(linha.PRC_PRODUTOCOMP ?? ''), PRO_NOME: linha.PRO_NOME ?? '',
        PRC_QUANTIDADE: Number(linha.PRC_QUANTIDADE ?? 0).toFixed(4), PRC_ORDEM: linha.PRC_ORDEM ? String(linha.PRC_ORDEM) : '', PRC_BAIXAR: linha.PRC_BAIXAR || 'S',
    });

    const p = dados?.PRODUTO;
    const editando = !!registro.PRC_CODIGO;

    return <>
        <PettModal show={showModal} title="Composição do Produto" size="xl" position="top" fechar={false}>
            <div className="row g-1 mb-2">
                <div className="col-lg-6 col-12">Produto: <strong>{produto?.PRO_CODIGO} - {produto?.PRO_NOME}</strong></div>
                <div className="col-lg-3 col-6">Custo da composição: <strong>{p ? formatarMoedaStr(p.PRO_PRECOCUSTOCOMP ?? 0) : ''}</strong></div>
                <div className="col-lg-3 col-6">Preço de custo: <strong>{p ? formatarMoedaStr(p.PRO_PRECOCUSTO ?? 0) : ''}</strong></div>
            </div>
            <div className="row g-1 mb-1">
                <PettFieldLoc size="col-lg-2 col-4" label="PRODUTO" name="PRC_PRODUTOCOMP" value={registro.PRC_PRODUTOCOMP} set={setRegistro} keyfilter="int"
                    readOnly={editando} disabled={editando}
                    onClick={() => setShowProdutosLoc(true)} onBlur={(e) => localizar(PRODUTOS, e.target.value, setRegistro, mapaProduto)}/>
                <PettFieldText size="col-lg-5 col-8" label="NOME" name="PRO_NOME" value={registro.PRO_NOME} readOnly disabled/>
                <PettFieldFloat size="col-lg-2 col-4" label="QUANTIDADE" name="PRC_QUANTIDADE" value={registro.PRC_QUANTIDADE} set={setRegistro} minDigits={4} maxDigits={4}/>
                <PettFieldText size="col-lg-1 col-4" label="ORDEM" name="PRC_ORDEM" value={registro.PRC_ORDEM} set={setRegistro} keyfilter="int"/>
                <PettFieldDrop size="col-lg-2 col-4" label="BAIXAR" name="PRC_BAIXAR" value={registro.PRC_BAIXAR} set={setRegistro} options={selectSimNao}/>
            </div>
            <div className="d-flex flex-wrap gap-1 mb-3">
                <PettButton caption="Sugerir ordenação" icone="menu" click={ordenar}/>
                <PettButton caption="Preço de venda da composição" icone="info" click={precoVenda}/>
                <PettButton caption="Árvore da composição" icone="opened_folder" click={() => setShowArvore(true)}/>
                <div className="ms-auto d-flex gap-1">
                    <PettButton caption={editando ? 'Salvar Alteração' : 'Incluir'} icone="checkmark" click={salvar}/>
                    <PettButton caption="Excluir" icone="trash_can" click={excluir} condicional={editando}/>
                    <PettButton caption="Novo" icone="plus" click={() => setRegistro(vazio)} condicional={editando}/>
                </div>
            </div>

            <PettGrid listagem={dados?.ITENS ?? []} rowSelect={editar}>
                <PettColumn field="PRC_PRODUTOCOMP" header="Código" align="right" alignHeader="right"></PettColumn>
                <PettColumn field="PRO_NOME" header="Produto"></PettColumn>
                <PettColumn field="PRO_UNIDADE" header="Un."></PettColumn>
                <PettColumn field="PRC_QUANTIDADE" header="Quantidade" align="right" alignHeader="right"></PettColumn>
                <PettColumn field="PRO_PRECOCUSTO" header="Preço Custo" body={(row) => formatarMoeda(row, 'PRO_PRECOCUSTO')} align="right" alignHeader="right"></PettColumn>
                <PettColumn field="PRO_PRECOCUSTOCOMP" header="Custo Total" body={(row) => formatarMoeda(row, 'PRO_PRECOCUSTOCOMP')} align="right" alignHeader="right"></PettColumn>
                <PettColumn field="PRO_COMPOSTO" header="Composto" align="center" alignHeader="center"></PettColumn>
                <PettColumn field="PRC_BAIXAR" header="Baixar" align="center" alignHeader="center"></PettColumn>
                <PettColumn field="PRC_ORDEM" header="Ordem" align="right" alignHeader="right"></PettColumn>
            </PettGrid>

            <PettModal.Footer>
                <div className="w-100 d-flex justify-content-end">
                    <PettButton caption="Fechar" icone="cancel" click={fechar}/>
                </div>
            </PettModal.Footer>
        </PettModal>

        <ProdutosLoc showModal={showProdutosLoc} onCloseModal={(data) => { selecionar(data, setRegistro, mapaProduto); setShowProdutosLoc(false); }}/>
        <ProdutosComposicaoArvore produto={produto} showModal={showArvore} onCloseModal={() => { setShowArvore(false); executar('composicao', {}); }}/>
    </>
}

export default ProdutosComposicao;
