//Atualizacoes:
//2026.12.08 - Criado: importar produtos de um arquivo XML de NF-e (FormProdutosImportar do Firenet, ops importarabrir, importarassociar,
//             importarcadastrar e importaralterar de firenet/produtos). O arquivo vem do computador do usuario e vai junto em cada op.
//2026.12.08 - Codigo local no PettBadge como texto: numero acima do max (99) aparecia como "99+".
//2026.12.09 - PettBadge com contador={false} (prop nova do pacote) no lugar do max alto.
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
import FamiliasLoc from '../../Componentes/Localizadores/FamiliasLoc';
import GruposLoc from '../../Componentes/Localizadores/GruposLoc';
import MarcasLoc from '../../Componentes/Localizadores/MarcasLoc';
import ProdutosLoc from '../../Componentes/Localizadores/ProdutosLoc';
import { formatarMoeda, tratarCatch } from '../../Funcoes';

// campos de cada alteracao: o que vai para o Phill (produto ja cadastrado) e o que fica no item (produto ainda nao cadastrado).
const ALTERACOES = {
    familia: { campo: 'PRO_FAMILIA', codigo: 'FAMILIA', descricao: 'FAM_DESCRICAO', loc: 'FAM_CODIGO', nome: 'família' },
    grupo:   { campo: 'PRO_GRUPO',   codigo: 'GRUPO',   descricao: 'GRU_DESCRICAO', loc: 'GRU_CODIGO', nome: 'grupo' },
    marca:   { campo: 'PRO_MARCA',   codigo: 'MARCA',   descricao: 'MAR_DESCRICAO', loc: 'MAR_CODIGO', nome: 'marca' },
};

// props: showModal, arquivo (File do XML), onCloseModal(cadastrou): cadastrou = true se algum produto foi cadastrado ou alterado.
function ProdutosImportarXML(props) {
    const { showModal, arquivo, onCloseModal } = props;
    const { logout, empresaSelecionada } = useContext(AuthContext);
    const [ xml, setXml ] = useState(null);             // { EMITENTE, CNPJ, IE, CLIENTE, CLI_NOME, FORNECEDOR, FOR_NOME, MENSAGENS, ITENS }
    const [ ajustes, setAjustes ] = useState({});       // SEQUENCIA -> { NOME, FAMILIA, FAM_DESCRICAO, ... } dos itens sem produto local
    const [ sequencia, setSequencia ] = useState(null);
    const [ mudou, setMudou ] = useState(false);
    const [ loc, setLoc ] = useState('');              // '', 'produto', 'familia', 'grupo', 'marca'
    const [ descricao, setDescricao ] = useState(null); // { NOME } com o modal de descricao aberto

    // chama a op com o arquivo; erro vai para o tratarCatch e devolve null.
    async function chamar(op, campos = {}, espera = 'Lendo o arquivo XML...') {
        PettMensagem.carregando('Processando...', espera);
        try {
            const formData = new FormData();
            formData.set('op', op);
            formData.set('empresa', empresaSelecionada.value);
            for (const c in campos) formData.set(c, campos[c] ?? '');
            formData.append('ARQUIVO', arquivo, arquivo.name);
            const response = await Api.post('firenet/produtos', formData);
            PettMensagem.fechar();
            if (response.data.erro === 'S') throw response;
            return response.data;
        } catch (error) {
            PettMensagem.fechar();
            tratarCatch('ProdutosImportarXML ' + op, error, logout);
            return null;
        }
    }

    function mostrar(dados) {
        setXml(dados.msg);
        const mensagens = dados.msg.MENSAGENS ?? [];
        if (mensagens.length > 0) PettMensagem.info('Importar XML', mensagens.join('\n'));
    }

    useEffect(() => {
        if (!showModal || !arquivo) return;
        setXml(null);
        setAjustes({});
        setSequencia(null);
        setMudou(false);
        (async () => {
            const r = await chamar('importarabrir');
            if (r) mostrar(r); else onCloseModal(false);   // XML invalido: fecha.
        })();
        //eslint-disable-next-line
    }, [showModal, arquivo]);

    // itens do XML com o que o usuario mudou na tela (so nos que ainda nao tem produto local).
    const itens = (xml?.ITENS ?? []).map(i => i.CODIGOLOCAL > 0 ? i : { ...i, ...(ajustes[i.SEQUENCIA] ?? {}) });
    const selecionado = itens.find(i => i.SEQUENCIA === sequencia) ?? null;
    const temLocal = selecionado?.CODIGOLOCAL > 0;
    const semProduto = itens.some(i => !(i.CODIGOLOCAL > 0));

    function ajustar(seq, campos) {
        setAjustes(prev => ({ ...prev, [seq]: { ...(prev[seq] ?? {}), ...campos } }));
    }

    // muda o item na tela depois de alterar o produto ja cadastrado (o Phill nao devolve o XML no importaralterar).
    function trocarNoItem(seq, campos) {
        setXml(prev => ({ ...prev, ITENS: prev.ITENS.map(i => i.SEQUENCIA === seq ? { ...i, ...campos } : i) }));
    }

    // ###### PRODUTO LOCAL (InformarOProdutoLocal1Click) ######
    async function produtoLocClose(data) {
        setLoc('');
        if (data.LOC !== true) return;
        const confirmou = await PettMensagem.confirmar('Informar o produto local?',
            'Associar o código do fornecedor (' + selecionado.CODIGO + ') ao produto ' + data.PRO_CODIGO + ' - ' + data.PRO_NOME + '?');
        if (!confirmou) return;
        const r = await chamar('importarassociar', { SEQUENCIA: selecionado.SEQUENCIA, PRO_CODIGO: data.PRO_CODIGO }, 'Associando o produto...');
        if (r) { mostrar(r); setMudou(true); }
    }

    // ###### FAMILIA, GRUPO E MARCA (AlterarFamilia/Grupo/Marca1Click) ######
    async function alteracaoLocClose(tipo, data) {
        setLoc('');
        if (data.LOC !== true) return;
        const a = ALTERACOES[tipo];
        const campos = { [a.codigo]: data[a.loc], [a.descricao]: data[a.descricao] };
        if (!temLocal) { ajustar(selecionado.SEQUENCIA, campos); return; }
        const confirmou = await PettMensagem.confirmar('Alterar o produto?',
            'Alterar a ' + a.nome + ' do produto ' + selecionado.CODIGOLOCAL + ' - ' + selecionado.PRO_NOME + ' para ' + data[a.descricao] + '?');
        if (!confirmou) return;
        const r = await chamar('importaralterar', { PRO_CODIGO: selecionado.CODIGOLOCAL, [a.campo]: data[a.loc] }, 'Alterando o produto...');
        if (r) { trocarNoItem(selecionado.SEQUENCIA, campos); setMudou(true); }
    }

    // ###### DESCRICAO (DBGrid1DblClick) ######
    async function salvarDescricao() {
        const nome = (descricao?.NOME ?? '').trim().toUpperCase();
        if (!nome) { PettMensagem.aviso('Ooops!', 'Informe a descrição.'); return; }
        setDescricao(null);
        if (!temLocal) { ajustar(selecionado.SEQUENCIA, { NOME: nome }); return; }
        const r = await chamar('importaralterar', { PRO_CODIGO: selecionado.CODIGOLOCAL, PRO_NOME: nome }, 'Alterando o produto...');
        if (r) { trocarNoItem(selecionado.SEQUENCIA, { PRO_NOME: nome }); setMudou(true); }
    }

    // ###### CADASTRAR (CadastrarProdutoSelecionado/CadastrarTodosOsProdutos1Click) ######
    async function cadastrar(todos) {
        const confirmou = await PettMensagem.confirmar('Cadastrar produtos?', todos
            ? 'Deseja cadastrar todos os produtos faltantes no sistema?'
            : 'Deseja cadastrar o produto selecionado (' + selecionado.NOME + ')?');
        if (!confirmou) return;
        const lista = itens.filter(i => !(i.CODIGOLOCAL > 0))
            .map(i => ({ SEQUENCIA: i.SEQUENCIA, NOME: i.NOME, FAMILIA: i.FAMILIA, GRUPO: i.GRUPO, MARCA: i.MARCA }));
        const campos = todos ? { TODOS: 'S' } : { SEQUENCIA: selecionado.SEQUENCIA };
        const r = await chamar('importarcadastrar', { ...campos, ITENS: JSON.stringify(lista) }, 'Cadastrando os produtos...');
        if (r) { mostrar(r); setMudou(true); }
    }

    const badge = (row) => row.CODIGOLOCAL > 0
        ? <PettBadge variant="green" contador={false}>{row.CODIGOLOCAL}</PettBadge>
        : <PettBadge variant="red">NÃO CADASTRADO</PettBadge>;
    const nomeDoItem = (row) => row.CODIGOLOCAL > 0 ? row.PRO_NOME : row.NOME;
    const codDesc = (codigo, desc) => codigo ? codigo + ' - ' + (desc ?? '') : '';

    return <>
        <PettModal show={showModal} title="Importar produtos de arquivo XML" fechar={false} size="xl">
            <PettIf condicional={!!xml}>
                <div className="row g-1 mb-1">
                    <PettFieldText size="col-lg-6 col-12" label="ARQUIVO" name="ARQUIVO" value={arquivo?.name ?? ''} readOnly disabled/>
                    <PettFieldText size="col-lg-6 col-12" label="EMITENTE" name="EMITENTE" value={xml?.EMITENTE ?? ''} readOnly disabled/>
                </div>
                <div className="row g-1 mb-1">
                    <PettFieldText size="col-lg-2 col-6" label="CNPJ/CPF" name="CNPJ" value={xml?.CNPJ ?? ''} readOnly disabled/>
                    <PettFieldText size="col-lg-2 col-6" label="IE" name="IE" value={xml?.IE ?? ''} readOnly disabled/>
                    <PettFieldText size="col-lg-4 col-12" label="CLIENTE" name="CLI_NOME" value={codDesc(xml?.CLIENTE, xml?.CLI_NOME)} readOnly disabled/>
                    <PettFieldText size="col-lg-4 col-12" label="FORNECEDOR" name="FOR_NOME" value={codDesc(xml?.FORNECEDOR, xml?.FOR_NOME)} readOnly disabled/>
                </div>

                <div className="d-flex flex-wrap gap-1 my-2">
                    <PettButton caption="Informar produto local" icone="search" click={() => setLoc('produto')} disabled={!selecionado || temLocal}/>
                    <PettButton caption="Cadastrar selecionado" icone="plus" click={() => cadastrar(false)} disabled={!selecionado || temLocal}/>
                    <PettButton caption="Cadastrar todos" icone="plus" click={() => cadastrar(true)} disabled={!semProduto}/>
                    <PettButton caption="Alterar" icone="pencil" disabled={!selecionado} menu={[
                        { rotulo: 'Descrição', onClick: () => setDescricao({ NOME: nomeDoItem(selecionado) ?? '' }) },
                        { rotulo: 'Família', onClick: () => setLoc('familia') },
                        { rotulo: 'Grupo', onClick: () => setLoc('grupo') },
                        { rotulo: 'Marca', onClick: () => setLoc('marca') },
                    ]}/>
                </div>

                <PettGrid listagem={itens} rowSelect={(row) => setSequencia(row.SEQUENCIA)}>
                    <PettColumn field="SEQUENCIA" header="Item" align="right" alignHeader="right"></PettColumn>
                    <PettColumn field="CODIGO" header="Código Forn."></PettColumn>
                    <PettColumn field="CODIGOLOCAL" header="Código Local" body={badge} align="center" alignHeader="center"></PettColumn>
                    <PettColumn field="NOME" header="Descrição" body={nomeDoItem}></PettColumn>
                    <PettColumn field="UNIDADE" header="Un."></PettColumn>
                    <PettColumn field="CODIGOBARRAS" header="Cód. Barras"></PettColumn>
                    <PettColumn field="CLASSFISCAL" header="NCM"></PettColumn>
                    <PettColumn field="VALORUNIT" header="Valor Unit." body={(row) => formatarMoeda(row, 'VALORUNIT')} align="right" alignHeader="right"></PettColumn>
                    <PettColumn field="FAM_DESCRICAO" header="Família" body={(row) => codDesc(row.FAMILIA, row.FAM_DESCRICAO)}></PettColumn>
                    <PettColumn field="GRU_DESCRICAO" header="Grupo" body={(row) => codDesc(row.GRUPO, row.GRU_DESCRICAO)}></PettColumn>
                    <PettColumn field="MAR_DESCRICAO" header="Marca" body={(row) => codDesc(row.MARCA, row.MAR_DESCRICAO)}></PettColumn>
                </PettGrid>
                <div className="small mt-2">
                    {selecionado ? 'Selecionado: item ' + selecionado.SEQUENCIA + ' - ' + nomeDoItem(selecionado) + '. ' : ''}
                    Nos itens não cadastrados, as alterações valem para o cadastro; nos cadastrados, alteram o produto na hora.
                </div>
            </PettIf>

            <PettModal.Footer>
                <div className="w-100 d-flex justify-content-end gap-1">
                    <PettButton caption="Fechar" icone="cancel" click={() => onCloseModal(mudou)}/>
                </div>
            </PettModal.Footer>
        </PettModal>

        <PettModal show={descricao !== null} title="Alterar descrição" fechar={false}>
            <div className="row g-1 mb-1">
                <PettFieldText size="col-12" label="DESCRIÇÃO" name="NOME" value={descricao?.NOME ?? ''} set={setDescricao} length={100} upper/>
            </div>
            <PettModal.Footer>
                <div className="w-100 d-flex justify-content-end gap-1">
                    <PettButton caption="Salvar" icone="checkmark" click={salvarDescricao}/>
                    <PettButton caption="Cancelar" icone="cancel" click={() => setDescricao(null)}/>
                </div>
            </PettModal.Footer>
        </PettModal>

        <ProdutosLoc showModal={loc === 'produto'} onCloseModal={produtoLocClose}/>
        <FamiliasLoc showModal={loc === 'familia'} onCloseModal={(data) => alteracaoLocClose('familia', data)}/>
        <GruposLoc showModal={loc === 'grupo'} onCloseModal={(data) => alteracaoLocClose('grupo', data)}/>
        <MarcasLoc showModal={loc === 'marca'} onCloseModal={(data) => alteracaoLocClose('marca', data)}/>
    </>
}

export default ProdutosImportarXML;
