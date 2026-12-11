//Atualizacoes:
//2026.12.11 - Criado: frente de caixa da NFC-e, rota /caixanfce (port do FormNfceCaixa e do FormNfcePagamento do Firenet; rota
//             firenet/caixanfce do Phill). O Caixa.jsx e o fluxo de caixa.
//             Tela cheia para teclado e leitor de codigo de barras (o leitor digita no campo do codigo; "3*codigo" informa a
//             quantidade). Teclas: F2 cliente/CPF, F3 localizar produto, F4 vendedor, F5 DAV, F6 cancelar item, F7 cancelar cupom,
//             F10 pagamento. O cupom em andamento fica no servidor: recarregar a pagina continua a venda. O DANFCE (PDF de 80 mm) e
//             impresso pelo navegador num iframe escondido (com o Chrome em --kiosk-printing, sai direto na impressora padrao).
//             Sem resposta da SEFAZ, o Phill entra em contingencia off-line sozinho e a tela avisa.
import { useContext, useEffect, useRef, useState } from 'react';
import { useNavigate } from 'react-router-dom';

import { PettAlert } from 'pett-componentes';
import { PettBadge } from 'pett-componentes';
import { PettButton } from 'pett-componentes';
import { PettColumn } from 'pett-componentes';
import { PettFieldMoney } from 'pett-componentes';
import { PettFieldText } from 'pett-componentes';
import { PettGrid } from 'pett-componentes';
import { PettIf } from 'pett-componentes';
import { PettMensagem } from 'pett-componentes';
import { PettModal } from 'pett-componentes';

import Api from '../../Api';
import { AuthContext } from '../../Contextos/Auth';
import ClientesLoc from '../../Componentes/Localizadores/ClientesLoc';
import ProdutosLoc from '../../Componentes/Localizadores/ProdutosLoc';
import VendedoresLoc from '../../Componentes/Localizadores/VendedoresLoc';
import { base64ParaBytes, formatarMoeda, formatarMoedaStr, tratarCatch } from '../../Funcoes';
import './CaixaNfce.css';

const numero = (v) => Number(v) || 0;

// "3*7891234567890" ou "1,5*123": quantidade e codigo.
function lerCodigo(texto) {
    const t = String(texto ?? '').trim();
    const i = t.indexOf('*');
    if (i < 0) return { codigo: t, quantidade: 1 };
    const quantidade = Number(t.slice(0, i).replace(',', '.')) || 1;
    return { codigo: t.slice(i + 1).trim(), quantidade };
}

const corSituacao = { AUTORIZADA: 'green', OFFLINE: 'orange', CONTINGENCIA: 'red', PENDENTE: 'orange' };

function CaixaNfce() {
    const { logout, empresaSelecionada } = useContext(AuthContext);
    const navigate = useNavigate();
    const [ status, setStatus ] = useState({ PARAMETROS: {} });
    const [ cupom, setCupom ] = useState(null);
    const [ entrada, setEntrada ] = useState({ CODIGO: '' });
    const [ chaveCampo, setChaveCampo ] = useState(0);        // muda para recriar o campo do codigo com o foco
    const [ ocupado, setOcupado ] = useState(false);
    const [ modal, setModal ] = useState('');                 // cliente, cpf, produto, vendedor, dav, item, pagamento, resultado, texto
    const [ davs, setDavs ] = useState([]);
    const [ formas, setFormas ] = useState([]);               // condicoes do cupom (CPG_CUPOM='S')
    const [ valores, setValores ] = useState({});             // P_<CPG_CODIGO>: valor pago
    const [ ajuste, setAjuste ] = useState({ DESCONTO: 0, PERCENTUAL: '', ACRESCIMO: 0 });
    const [ cpf, setCpf ] = useState({ CPF: '' });
    const [ itemCancelar, setItemCancelar ] = useState({ SEQUENCIA: '' });
    const [ resultado, setResultado ] = useState(null);       // retorno do finalizar
    const [ texto, setTexto ] = useState(null);               // { titulo, texto }
    const iframe = useRef(null);

    const itens = cupom?.ITENS ?? [];
    const ultimo = itens.length > 0 ? itens[itens.length - 1] : null;
    const total = numero(cupom?.NFC_VALORTOTAL);
    const online = status.PARAMETROS?.ONLINE !== 'N';
    const homologacao = String(status.PARAMETROS?.PAR_TIPOAMBIENTENFCE ?? '').trim() === '2';

    const focar = () => setChaveCampo(k => k + 1);

    async function chamar(op, campos = {}) {
        const formData = new FormData();
        formData.set('op', op);
        formData.set('empresa', empresaSelecionada.value);
        for (const c in campos) formData.set(c, campos[c] ?? '');
        const response = await Api.post('firenet/caixanfce', formData);
        if (response.data.erro === 'S') throw response;
        return response.data.msg;
    }

    // chama a op mostrando a espera; erro vai para o tratarCatch e devolve null.
    async function executar(op, campos = {}, espera = '') {
        setOcupado(true);
        if (espera) PettMensagem.carregando('Processando...', espera);
        try {
            const dados = await chamar(op, campos);
            if (espera) PettMensagem.fechar();
            return dados;
        } catch (error) {
            if (espera) PettMensagem.fechar();
            tratarCatch('Caixa ' + op, error, logout);
            return null;
        } finally {
            setOcupado(false);
        }
    }

    async function carregarStatus() {
        const dados = await executar('status');
        if (!dados) return;
        setStatus(dados);
        setCupom(dados.CUPOM ?? null);
        focar();
    }

    useEffect(() => {
        carregarStatus();
        //eslint-disable-next-line
    },[empresaSelecionada.value]);

    // ###### VENDA ######

    async function incluirItem(codigoInformado) {
        const { codigo, quantidade } = lerCodigo(codigoInformado ?? entrada.CODIGO);
        if (!codigo || ocupado) return;
        const dados = await executar('item', { NFC_CODIGO: cupom?.NFC_CODIGO ?? 0, CODIGO: codigo, QUANTIDADE: quantidade });
        setEntrada({ CODIGO: '' });
        if (dados) setCupom(dados);
        focar();
    }

    async function cancelarItem(sequencia) {
        if (!cupom) return;
        if (!await PettMensagem.confirmar('Cancelar item', 'Cancelar o item ' + sequencia + '?')) return;
        const dados = await executar('cancelaritem', { NFC_CODIGO: cupom.NFC_CODIGO, SEQUENCIA: sequencia });
        if (dados) setCupom(dados);
        setModal('');
        focar();
    }

    async function cancelarCupom() {
        if (!cupom) return;
        if (!await PettMensagem.confirmar('Cancelar cupom', 'Cancelar o cupom ' + cupom.NFC_CODIGO + ' em andamento?' +
            (numero(cupom.NFC_VENDA) > 0 ? ' O DAV ' + cupom.NFC_VENDA + ' volta para aberto.' : ''))) return;
        const dados = await executar('cancelarcupom', { NFC_CODIGO: cupom.NFC_CODIGO });
        if (dados === null) return;
        setCupom(null);
        focar();
    }

    async function identificarCliente(campos) {
        const dados = await executar('cliente', { NFC_CODIGO: cupom?.NFC_CODIGO ?? 0, ...campos });
        if (dados) setCupom(dados);
        setModal('');
        focar();
    }

    async function identificarVendedor(codigo) {
        if (!cupom) { PettMensagem.aviso('Ooops!', 'Não existe venda em andamento.'); return; }
        const dados = await executar('vendedor', { NFC_CODIGO: cupom.NFC_CODIGO, VEN_CODIGO: codigo });
        if (dados) setCupom(dados);
        setModal('');
        focar();
    }

    async function abrirDavs() {
        if (cupom) { PettMensagem.aviso('Ooops!', 'Existe uma venda em andamento.'); return; }
        const dados = await executar('davs');
        if (!dados) return;
        if (dados.length === 0) { PettMensagem.info('DAV', 'Não existem DAVs em aberto.'); return; }
        setDavs(dados);
        setModal('dav');
    }

    async function carregarDav(dav) {
        setModal('');
        const dados = await executar('dav', { VED_CODIGO: dav.VED_CODIGO }, 'Carregando o DAV ' + dav.VED_CODIGO + '...');
        if (dados) {
            setCupom(dados);
            PettMensagem.sucesso('DAV carregado', 'Prossiga com o pagamento (F10).');
        }
        focar();
    }

    // ###### PAGAMENTO ######

    function preencherFormas(lista, totalCupom) {
        const v = {};
        const padrao = lista.find(f => f.CPG_PADRAO === 'S') ?? lista[0];
        lista.forEach(f => v['P_' + f.CPG_CODIGO] = f === padrao ? totalCupom : 0);
        setValores(v);
    }

    async function abrirPagamento() {
        if (!cupom || itens.length === 0) { PettMensagem.aviso('Ooops!', 'A venda não contém itens.'); return; }
        if (total <= 0) { PettMensagem.aviso('Ooops!', 'A venda está com valor zero.'); return; }
        let lista = formas;
        if (lista.length === 0) {
            lista = await executar('pagamentos') ?? [];
            setFormas(lista);
        }
        if (lista.length === 0) { PettMensagem.aviso('Ooops!', 'Nenhuma condição de pagamento está marcada para o cupom.'); return; }
        preencherFormas(lista, total);
        setAjuste({ DESCONTO: 0, PERCENTUAL: '', ACRESCIMO: 0 });
        setModal('pagamento');
    }

    async function aplicarAjuste(op) {
        const campos = op === 'desconto'
            ? (numero(ajuste.PERCENTUAL) > 0 ? { PERCENTUAL: ajuste.PERCENTUAL } : { VALOR: ajuste.DESCONTO })
            : { VALOR: ajuste.ACRESCIMO };
        const dados = await executar(op, { NFC_CODIGO: cupom.NFC_CODIGO, ...campos });
        if (!dados) return;
        setCupom(dados);
        preencherFormas(formas, numero(dados.NFC_VALORTOTAL));
    }

    const pago = formas.reduce((s, f) => s + numero(valores['P_' + f.CPG_CODIGO]), 0);
    const troco = Math.max(0, pago - total);
    const falta = Math.max(0, total - pago);

    async function finalizar() {
        if (pago < total) { PettMensagem.aviso('Ooops!', 'O valor pago é menor que o total da venda.'); return; }
        const pagamentos = formas
            .map(f => ({ CPG_CODIGO: f.CPG_CODIGO, VALOR: numero(valores['P_' + f.CPG_CODIGO]) }))
            .filter(p => p.VALOR > 0);
        setModal('');
        const dados = await executar('finalizar', { NFC_CODIGO: cupom.NFC_CODIGO, PAGAMENTOS: JSON.stringify(pagamentos) }, 'Emitindo a NFC-e...');
        if (!dados) { setModal('pagamento'); return; }
        setResultado(dados);
        setModal('resultado');
        setCupom(null);
        if (status.PARAMETROS?.PAR_NFCEIMPRIMIR === 'S' && dados.SITUACAO !== 'PENDENTE') imprimir(dados.NFC_CODIGO);
        // a contingencia pode ter sido ligada: atualiza a faixa e os pendentes.
        const novo = await executar('status');
        if (novo) setStatus(novo);
    }

    // DANFCE em PDF num iframe escondido; o navegador imprime (sem a janela com --kiosk-printing).
    async function imprimir(codigo) {
        const pdf = await executar('danfce', { NFC_CODIGO: codigo });
        if (!pdf) return;
        const url = URL.createObjectURL(new Blob([base64ParaBytes(pdf)], { type: 'application/pdf' }));
        const f = iframe.current;
        if (!f) return;
        f.onload = () => {
            try { f.contentWindow.focus(); f.contentWindow.print(); } catch { window.open(url, '_blank'); }
        };
        f.src = url;
    }

    function fecharResultado() {
        setModal('');
        setResultado(null);
        focar();
    }

    // ###### SEFAZ ######

    async function alternarContingencia() {
        const ligar = online;
        if (!await PettMensagem.confirmar('Contingência off-line', ligar
            ? 'Ligar a contingência off-line? As vendas passam a ser emitidas sem a SEFAZ e precisam ser transmitidas depois.'
            : 'Desligar a contingência off-line? As vendas voltam a ser enviadas para a SEFAZ na hora.')) return;
        const dados = await executar('contingencia', { LIGAR: ligar ? 'S' : 'N' });
        if (dados) carregarStatus();
    }

    async function statusServico() {
        const dados = await executar('statusservico', {}, 'Consultando a SEFAZ...');
        if (dados) setTexto({ titulo: 'Status do serviço: ' + dados.CSTAT + ' - ' + dados.XMOTIVO, texto: dados.LOG });
    }

    // ###### TECLADO ######

    const acoes = useRef({});
    acoes.current = {
        F2: () => setModal('cliente'),
        F3: () => setModal('produto'),
        F4: () => setModal('vendedor'),
        F5: abrirDavs,
        F6: () => { if (cupom) { setItemCancelar({ SEQUENCIA: '' }); setModal('item'); } },
        F7: cancelarCupom,
        F10: abrirPagamento,
    };

    useEffect(() => {
        const tecla = (e) => {
            const acao = acoes.current[e.key];
            if (!acao) return;
            e.preventDefault(); // o F5 recarregaria a pagina.
            if (modal === '' && !ocupado) acao();
        };
        window.addEventListener('keydown', tecla);
        return () => window.removeEventListener('keydown', tecla);
    }, [modal, ocupado]);

    return <div className="caixa">
        <div className="caixa-topo">
            <div className="caixa-titulo">Caixa NFC-e</div>
            <PettBadge variant={online ? 'green' : 'red'} contador={false}>{online ? 'ONLINE' : 'CONTINGÊNCIA OFF-LINE'}</PettBadge>
            <PettIf condicional={homologacao}><PettBadge variant="orange" contador={false}>HOMOLOGAÇÃO</PettBadge></PettIf>
            <PettIf condicional={numero(status.PENDENTES) > 0}>
                <PettBadge variant="orange" contador={false}>{status.PENDENTES} NFC-e pendente(s)</PettBadge>
            </PettIf>
            <div className="caixa-topo-botoes">
                <PettButton caption="Status SEFAZ" icone="nfe" click={statusServico}/>
                <PettButton caption={online ? 'Ligar contingência' : 'Desligar contingência'} icone="gear" click={alternarContingencia}/>
                <PettButton caption="Notas" icone="search" click={() => navigate('/nfces')}/>
                <PettButton caption="Sair" icone="cancel" click={() => navigate('/')}/>
            </div>
        </div>

        <PettIf condicional={!online}>
            <PettAlert variant="red" titulo="Contingência off-line ligada" className="mb-2">
                As vendas estão sendo emitidas sem a SEFAZ. Desligue a contingência quando a SEFAZ voltar e transmita as notas pendentes.
            </PettAlert>
        </PettIf>

        <div className="caixa-corpo">
            <div className="caixa-itens">
                <PettGrid listagem={itens} rowSelect={(i) => cancelarItem(i.NCI_SEQUENCIA)}>
                    <PettColumn field="NCI_SEQUENCIA" header="Item" align="center" alignHeader="center"></PettColumn>
                    <PettColumn field="NCI_PRODUTO" header="Código"></PettColumn>
                    <PettColumn field="NCI_DESCRICAO" header="Descrição"></PettColumn>
                    <PettColumn field="NCI_QUANTIDADE" header="Qtde" align="right" alignHeader="right"></PettColumn>
                    <PettColumn field="NCI_UNIDADE" header="Un." align="center" alignHeader="center"></PettColumn>
                    <PettColumn field="NCI_VALORUNIT" header="Unitário" body={(r) => formatarMoeda(r, 'NCI_VALORUNIT')} align="right" alignHeader="right"></PettColumn>
                    <PettColumn field="NCI_VALORTOTAL" header="Total" body={(r) => formatarMoeda(r, 'NCI_VALORTOTAL')} align="right" alignHeader="right"></PettColumn>
                </PettGrid>
                <PettIf condicional={itens.length === 0}>
                    <div className="caixa-livre">CAIXA LIVRE</div>
                </PettIf>
            </div>

            <div className="caixa-painel">
                <div className="caixa-codigo" onKeyDown={(e) => { if (e.key === 'Enter') { e.preventDefault(); incluirItem(); } }}>
                    <PettFieldText key={chaveCampo} autoFocus size="col-12" label="CÓDIGO OU CÓDIGO DE BARRAS (QTDE*CÓDIGO)" name="CODIGO"
                        value={entrada.CODIGO} set={setEntrada} disabled={ocupado}/>
                </div>

                <div className="caixa-ultimo">
                    <div className="caixa-rotulo">Último item</div>
                    <div className="caixa-ultimo-nome">{ultimo ? ultimo.NCI_DESCRICAO : '-'}</div>
                    <div>{ultimo ? numero(ultimo.NCI_QUANTIDADE).toLocaleString('pt-BR') + ' x ' + formatarMoedaStr(ultimo.NCI_VALORUNIT) : ''}</div>
                </div>

                <div className="caixa-total">
                    <div className="caixa-rotulo">Total</div>
                    <div className="caixa-total-valor">{formatarMoedaStr(total)}</div>
                    <PettIf condicional={numero(cupom?.NFC_DESCVALOR) > 0}><div>Desconto: {formatarMoedaStr(cupom?.NFC_DESCVALOR)}</div></PettIf>
                    <PettIf condicional={numero(cupom?.NFC_ACREVALOR) > 0}><div>Acréscimo: {formatarMoedaStr(cupom?.NFC_ACREVALOR)}</div></PettIf>
                </div>

                <div className="caixa-dados">
                    <div><span className="caixa-rotulo">Cupom:</span> {cupom?.NFC_CODIGO ?? '-'} {numero(cupom?.NFC_VENDA) > 0 ? '(DAV ' + cupom.NFC_VENDA + ')' : ''}</div>
                    <div><span className="caixa-rotulo">Cliente:</span> {cupom ? cupom.NFC_CLIENTE + ' - ' + (cupom.NFC_NOME ?? '') : '-'} {cupom?.NFC_CPF || cupom?.NFC_CNPJ || ''}</div>
                    <div><span className="caixa-rotulo">Vendedor:</span> {cupom ? (cupom.NFC_VENDEDOR ?? '') + ' - ' + (cupom.VEN_NOME ?? '') : (status.VEN_NOME || '-')}</div>
                </div>

                <div className="caixa-teclas">
                    <PettButton caption="F2 Cliente"        click={() => setModal('cliente')}/>
                    <PettButton caption="CPF na nota"       click={() => { setCpf({ CPF: '' }); setModal('cliente-cpf'); }}/>
                    <PettButton caption="F3 Produto"        click={() => setModal('produto')}/>
                    <PettButton caption="F4 Vendedor"       click={() => setModal('vendedor')} disabled={!cupom}/>
                    <PettButton caption="F5 DAV"            click={abrirDavs} disabled={!!cupom}/>
                    <PettButton caption="F6 Cancelar item"  click={() => { setItemCancelar({ SEQUENCIA: '' }); setModal('item'); }} disabled={!cupom}/>
                    <PettButton caption="F7 Cancelar cupom" variant="red" click={cancelarCupom} disabled={!cupom}/>
                    <PettButton caption="F10 Pagamento"     variant="green" size="lg" click={abrirPagamento} disabled={!cupom}/>
                </div>
            </div>
        </div>

        <iframe ref={iframe} title="danfce" className="caixa-impressao"/>

        <ProdutosLoc showModal={modal === 'produto'} onCloseModal={(d) => { setModal(''); if (d.LOC) incluirItem(String(d.PRO_CODIGO)); else focar(); }}/>
        <ClientesLoc showModal={modal === 'cliente'} onCloseModal={(d) => { if (d.LOC) identificarCliente({ CLI_CODIGO: d.CLI_CODIGO }); else { setModal(''); focar(); } }}/>
        <VendedoresLoc showModal={modal === 'vendedor'} onCloseModal={(d) => { if (d.LOC) identificarVendedor(d.VEN_CODIGO); else { setModal(''); focar(); } }}/>

        <PettModal show={modal === 'cliente-cpf'} title="CPF/CNPJ na nota" fechar={false} size="md">
            <PettFieldText size="col-12" label="CPF OU CNPJ DO CONSUMIDOR" name="CPF" value={cpf.CPF} set={setCpf} keyfilter="int" autoFocus/>
            <PettModal.Footer>
                <div className="w-100 d-flex justify-content-end gap-1">
                    <PettButton caption="Confirmar" icone="checkmark" click={() => identificarCliente({ CLI_CODIGO: cupom?.NFC_CLIENTE ?? 1, CPF: cpf.CPF })}/>
                    <PettButton caption="Cancelar" icone="cancel" click={() => { setModal(''); focar(); }}/>
                </div>
            </PettModal.Footer>
        </PettModal>

        <PettModal show={modal === 'item'} title="Cancelar item" fechar={false} size="sm">
            <PettFieldText size="col-12" label="NÚMERO DO ITEM" name="SEQUENCIA" value={itemCancelar.SEQUENCIA} set={setItemCancelar} keyfilter="int" autoFocus/>
            <PettModal.Footer>
                <div className="w-100 d-flex justify-content-end gap-1">
                    <PettButton caption="Cancelar item" icone="trash_can" variant="red" click={() => cancelarItem(itemCancelar.SEQUENCIA)}/>
                    <PettButton caption="Voltar" icone="cancel" click={() => { setModal(''); focar(); }}/>
                </div>
            </PettModal.Footer>
        </PettModal>

        <PettModal show={modal === 'dav'} title="DAVs em aberto" fechar={false} size="lg">
            <PettGrid listagem={davs} rowSelect={carregarDav}>
                <PettColumn field="VED_CODIGO" header="Pedido"></PettColumn>
                <PettColumn field="CLI_NOME" header="Cliente"></PettColumn>
                <PettColumn field="VEN_NOME" header="Vendedor"></PettColumn>
                <PettColumn field="VED_VALORTOTAL" header="Valor" body={(r) => formatarMoeda(r, 'VED_VALORTOTAL')} align="right" alignHeader="right"></PettColumn>
            </PettGrid>
            <PettModal.Footer>
                <div className="w-100 d-flex justify-content-end">
                    <PettButton caption="Voltar" icone="cancel" click={() => { setModal(''); focar(); }}/>
                </div>
            </PettModal.Footer>
        </PettModal>

        <PettModal show={modal === 'pagamento'} title={'Pagamento do cupom ' + (cupom?.NFC_CODIGO ?? '')} fechar={false} size="lg">
            <div className="caixa-pagamento-total">Total: {formatarMoedaStr(total)}</div>
            <div className="row g-1 mb-2">
                {formas.map(f =>
                    <PettFieldMoney key={f.CPG_CODIGO} size="col-md-4 col-sm-6" label={f.CPG_DESCRICAO} name={'P_' + f.CPG_CODIGO}
                        value={valores['P_' + f.CPG_CODIGO] ?? 0} set={setValores}/>
                )}
            </div>
            <div className="d-flex flex-wrap gap-3 mb-3">
                <span>Pago: <strong>{formatarMoedaStr(pago)}</strong></span>
                <span>Falta: <strong>{formatarMoedaStr(falta)}</strong></span>
                <span>Troco: <strong className="caixa-troco">{formatarMoedaStr(troco)}</strong></span>
            </div>
            <strong>Desconto e acréscimo</strong> <span className="small">(um anula o outro, como no Firenet)</span>
            <div className="row g-1 align-items-end pt-1">
                <PettFieldMoney size="col-md-3 col-sm-6" label="DESCONTO (R$)" name="DESCONTO" value={ajuste.DESCONTO} set={setAjuste}/>
                <PettFieldText size="col-md-2 col-sm-6" label="OU DESCONTO (%)" name="PERCENTUAL" value={ajuste.PERCENTUAL} set={setAjuste} keyfilter="num"/>
                <div className="col-md-2 col-sm-12"><PettButton caption="Aplicar" click={() => aplicarAjuste('desconto')}/></div>
                <PettFieldMoney size="col-md-3 col-sm-6" label="ACRÉSCIMO (R$)" name="ACRESCIMO" value={ajuste.ACRESCIMO} set={setAjuste}/>
                <div className="col-md-2 col-sm-6"><PettButton caption="Aplicar" click={() => aplicarAjuste('acrescimo')}/></div>
            </div>
            <PettModal.Footer>
                <div className="w-100 d-flex justify-content-end gap-1">
                    <PettButton caption="Finalizar venda" icone="checkmark" variant="green" size="lg" click={finalizar} disabled={ocupado || pago < total}/>
                    <PettButton caption="Continuar a venda" icone="cancel" click={() => { setModal(''); focar(); }}/>
                </div>
            </PettModal.Footer>
        </PettModal>

        <PettModal show={modal === 'resultado'} title={resultado?.SITUACAO === 'AUTORIZADA' ? 'Venda concluída' : 'Atenção'} fechar={false} size="md">
            <PettAlert variant={corSituacao[resultado?.SITUACAO] ?? 'blue'} titulo={'Cupom ' + (resultado?.NFC_CODIGO ?? '')}>
                {resultado?.MENSAGEM}
            </PettAlert>
            <PettIf condicional={numero(resultado?.NFCE?.NFC_VALORTROCO) > 0}>
                <div className="caixa-pagamento-total mt-3">Troco: {formatarMoedaStr(resultado?.NFCE?.NFC_VALORTROCO)}</div>
            </PettIf>
            <PettModal.Footer>
                <div className="w-100 d-flex justify-content-end gap-1">
                    <PettButton caption="Imprimir DANFCE" icone="print" click={() => imprimir(resultado?.NFC_CODIGO)} disabled={resultado?.SITUACAO === 'PENDENTE'}/>
                    <PettButton caption="Log" icone="menu" click={() => setTexto({ titulo: 'Log da venda', texto: resultado?.LOG })}/>
                    <PettButton caption="Nova venda" icone="checkmark" variant="green" click={fecharResultado}/>
                </div>
            </PettModal.Footer>
        </PettModal>

        <PettModal show={!!texto} title={texto?.titulo ?? ''} fechar={false} size="lg">
            <div className="font-monospace small" style={{ whiteSpace: 'pre-wrap', maxHeight: '60vh', overflow: 'auto' }}>{texto?.texto}</div>
            <PettModal.Footer>
                <div className="w-100 d-flex justify-content-end">
                    <PettButton caption="Fechar" icone="cancel" click={() => setTexto(null)}/>
                </div>
            </PettModal.Footer>
        </PettModal>
    </div>
}

export default CaixaNfce;
