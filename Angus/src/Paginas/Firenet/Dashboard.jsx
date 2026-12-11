//Atualizacoes:
//2026.12.10 - Criado: dashboard (FormDashboard do Firenet, rota firenet/dashboard). Aba Geral (vendas e contas a receber/pagar da
//             empresa, op geral) e aba Vendedor (clientes, vendas, classificacao, meta e atendimentos no periodo, op vendedor).
//             O usuario vendedor abre direto na aba Vendedor e so ve o proprio vendedor (o Phill confere).
import { useContext, useEffect, useRef, useState } from 'react';

import { PettAlert } from 'pett-componentes';
import { PettButton } from 'pett-componentes';
import { PettColumn } from 'pett-componentes';
import { PettFieldDate } from 'pett-componentes';
import { PettFieldLoc } from 'pett-componentes';
import { PettFieldText } from 'pett-componentes';
import { PettGraphic } from 'pett-componentes';
import { PettGrid } from 'pett-componentes';
import { PettIf } from 'pett-componentes';
import { PettMensagem } from 'pett-componentes';
import { PettTab } from 'pett-componentes';
import { PettTabPanel } from 'pett-componentes';

import Api from '../../Api';
import { AuthContext } from '../../Contextos/Auth';
import { useLocalizar, VENDEDORES } from '../../Hooks/useLocalizar';
import { useRelatorio } from '../../Hooks/useRelatorio';
import { useVendedorUsuario } from '../../Hooks/useVendedorUsuario';
import BarraOpcoes from '../../Componentes/BarraOpcoes';
import BarraSuperior from '../../Componentes/BarraSuperior';
import ColunaCentral from '../../Componentes/ColunaCentral';
import Loading from '../../Componentes/Loading';
import Rodape from '../../Componentes/Rodape';
import VendedoresLoc from '../../Componentes/Localizadores/VendedoresLoc';
import { formatarDataFb, formatarDataStr, primeiroDiaMes, tratarCatch } from '../../Funcoes';
import './Dashboard.css';

const ABA_GERAL = 0;
const ABA_VENDEDOR = 1;

const mapaVendedores = { VENDEDOR: 'VEN_CODIGO', VEN_NOME: 'VEN_NOME' };

const moeda = (valor) => Number(valor || 0).toLocaleString('pt-BR', { style: 'currency', currency: 'BRL' });
const inteiro = (valor) => Number(valor || 0).toLocaleString('pt-BR');

// cartao com titulo (o PettGraphic nao desenha titulo).
const Cartao = ({ titulo, children }) => (
    <div className="dash-card">
        <h3 className="dash-titulo">{titulo}</h3>
        {children}
    </div>
);

const Numero = ({ rotulo, valor }) => (
    <div className="col-lg col-md-4 col-6">
        <div className="dash-numero">
            <div className="dash-numero-rotulo">{rotulo}</div>
            <div className="dash-numero-valor">{valor}</div>
        </div>
    </div>
);

function Dashboard() {
    const { logout, empresaSelecionada } = useContext(AuthContext);
    const { localizar, selecionar } = useLocalizar();
    const { imprimir } = useRelatorio('firenet/clientes', 'Dashboard classificacao');
    const [ aba, setAba ] = useState(ABA_GERAL);
    const [ geral, setGeral ] = useState(null);
    const [ erroGeral, setErroGeral ] = useState('');
    const [ carregandoGeral, setCarregandoGeral ] = useState(false);
    const [ vendedor, setVendedor ] = useState(null);
    const [ erroVendedor, setErroVendedor ] = useState('');
    const [ fixo, setFixo ] = useState(false);              // usuario vendedor: nao troca o vendedor
    const [ showLoc, setShowLoc ] = useState(false);
    const [ filtros, setFiltros ] = useState({
        DATAINICIAL: formatarDataFb(primeiroDiaMes()),
        DATAFINAL: formatarDataFb(new Date()),
        VENDEDOR: '', VEN_NOME: '',
    });
    const vendedorCarregado = useRef(false);

    // usuario vendedor: abre na aba dele, com o vendedor preenchido.
    useVendedorUsuario((v) => {
        setFiltros((f) => ({ ...f, VENDEDOR: v.VEN_CODIGO, VEN_NOME: v.VEN_NOME }));
        setFixo(true);
        setAba(ABA_VENDEDOR);
    });

    // POST no firenet/dashboard. Os erros ficam na propria aba (sem janela), porque cada aba carrega sozinha
    // e o usuario pode nao ter acesso a uma delas.
    async function postDashboard(op, campos, setErro) {
        const formData = new FormData();
        formData.set('op', op);
        formData.set('empresa', empresaSelecionada.value);
        Object.entries(campos).forEach(([campo, valor]) => formData.set(campo, valor ?? ''));
        setErro('');
        try {
            const response = await Api.post('firenet/dashboard', formData);
            if (response.data.erro === 'S') throw response;
            return response.data.msg;
        } catch (error) {
            const data = error.data ?? error.response?.data;
            if (data?.token === 'expirado') { logout(); return null; }
            if (data?.msg) setErro(data.msg);
            else tratarCatch('Dashboard '+op, error, logout);
            return null;
        }
    }

    async function carregarGeral() {
        setCarregandoGeral(true);
        const dados = await postDashboard('geral', {}, setErroGeral);
        if (dados) setGeral(dados);
        setCarregandoGeral(false);
    }

    async function filtrar() {
        if (!filtros.DATAINICIAL || !filtros.DATAFINAL) { PettMensagem.aviso('Ooops!', 'Informe o período.'); return; }
        if (formatarDataFb(filtros.DATAINICIAL) > formatarDataFb(filtros.DATAFINAL)) { PettMensagem.aviso('Ooops!', 'A data inicial não pode ser maior que a data final.'); return; }
        PettMensagem.carregando('Processando...', 'Carregando os números do vendedor...');
        const dados = await postDashboard('vendedor', {
            DATAINICIAL: formatarDataFb(filtros.DATAINICIAL),
            DATAFINAL: formatarDataFb(filtros.DATAFINAL),
            VENDEDOR: filtros.VENDEDOR || '0',
        }, setErroVendedor);
        PettMensagem.fechar();
        if (!dados) return;
        setVendedor(dados);
        setFixo(dados.VENDEDORFIXO === 'S');
        // o Phill devolve o vendedor usado (o do usuario, quando ele e vendedor).
        setFiltros((f) => ({ ...f, VENDEDOR: Number(dados.VENDEDOR) > 0 ? dados.VENDEDOR : '', VEN_NOME: dados.VEN_NOME || '' }));
    }

    useEffect(() => {
        carregarGeral();
        //eslint-disable-next-line
    }, []);

    // a aba do vendedor carrega na primeira vez que abre.
    useEffect(() => {
        if (aba === ABA_VENDEDOR && !vendedorCarregado.current) {
            vendedorCarregado.current = true;
            filtrar();
        }
        //eslint-disable-next-line
    }, [aba]);

    function imprimirClassificacao() {
        imprimir({
            op: 'rel12',
            datainicial: formatarDataFb(filtros.DATAINICIAL),
            datafinal: formatarDataFb(filtros.DATAFINAL),
            CLI_STATUS: 'TODOS', CLI_TIPOPESSOA: 'TODOS',
            CLI_VENDEDOR: filtros.VENDEDOR || '', VEN_NOME: filtros.VEN_NOME || '',
            CLI_TELEVENDA: '', VEN_NOME2: '', CLI_ATIVIDADE: '', ATI_DESCRICAO: '', CID_CODIGO: '', CID_NOME: '',
            CLI_MAILING: '', MAI_DESCRICAO: '', CLI_LOCAL: '', LCA_DESCRICAO: '', CLI_ESTADOCODIGO: '', ESD_NOME: '',
            DIAS: '0', MES: String(new Date().getMonth() + 1),
        });
    }

    // a receber x a pagar, em dia e atrasado (colunas empilhadas).
    const totais = geral?.TOTAIS ?? [];
    const valorTotal = (i) => Number(totais[i]?.VALOR || 0);
    const dadosTotais = totais.length < 4 ? [] : [
        { GRUPO: 'A RECEBER', EMDIA: valorTotal(0), ATRASADO: valorTotal(1) },
        { GRUPO: 'A PAGAR', EMDIA: valorTotal(2), ATRASADO: valorTotal(3) },
    ];

    const classificacao = (vendedor?.CLASSIFICACAO ?? []).map((c) => ({ ...c, ROTULO: c.DIAS ? c.DESCRICAO+' ('+c.DIAS+')' : c.DESCRICAO }));
    const meta = vendedor?.META;
    const percentualMeta = Number(meta?.PERCENTUAL || 0);

    return <>
        <BarraSuperior />
        <BarraOpcoes titulo="Dashboard" linkBack="/">
            <PettButton caption="Atualizar" icone="reset" click={() => aba === ABA_GERAL ? carregarGeral() : filtrar()}/>
        </BarraOpcoes>

        <ColunaCentral left="false" right="false" className="container-fluid pt-3">
            <PettTab activeIndex={aba} onTabChange={setAba} renderAllPanels>

                <PettTabPanel header="Geral">
                    <PettIf condicional={!!erroGeral}>
                        <PettAlert variant="orange" className="mt-2 mb-2">{erroGeral}</PettAlert>
                    </PettIf>
                    <Loading status={carregandoGeral}/>
                    <PettIf condicional={!!geral && !carregandoGeral}>
                        <div className="row g-2 mt-1 mb-4">
                            <div className="col-lg-6">
                                <Cartao titulo="Vendas dos últimos 12 meses">
                                    <PettGraphic tipo="colunas" titulo="Vendas dos últimos 12 meses" dados={geral?.VENDAS ?? []} categoria="MES"
                                        series={[{ campo: 'VALOR', nome: 'Vendas' }]} formatar={moeda}/>
                                </Cartao>
                            </div>
                            <div className="col-lg-6">
                                <Cartao titulo="Contas recebidas x contas pagas nos últimos 12 meses">
                                    <PettGraphic tipo="linhas" titulo="Contas recebidas x contas pagas nos últimos 12 meses" dados={geral?.MENSAIS ?? []} categoria="MES"
                                        series={[{ campo: 'RECEBIDO', nome: 'Contas recebidas' }, { campo: 'PAGO', nome: 'Contas pagas' }]} formatar={moeda}/>
                                </Cartao>
                            </div>
                            <div className="col-lg-6">
                                <Cartao titulo="Contas a receber nos próximos 12 meses">
                                    <PettGraphic tipo="colunas" titulo="Contas a receber nos próximos 12 meses" dados={geral?.RECEBER ?? []} categoria="MES"
                                        series={[{ campo: 'VALOR', nome: 'A receber' }]} formatar={moeda}/>
                                </Cartao>
                            </div>
                            <div className="col-lg-6">
                                <Cartao titulo="Geral contas a receber e pagar">
                                    <PettGraphic tipo="colunas" titulo="Geral contas a receber e pagar" dados={dadosTotais} categoria="GRUPO" empilhado
                                        series={[{ campo: 'EMDIA', nome: 'Em dia' }, { campo: 'ATRASADO', nome: 'Atrasado' }]} formatar={moeda} altura={220}/>
                                    <div className="mt-2">
                                        {totais.map((t) => (
                                            <div key={t.DESCRICAO} className="dash-linha"><span>{t.DESCRICAO}</span><strong>{moeda(t.VALOR)}</strong></div>
                                        ))}
                                    </div>
                                </Cartao>
                            </div>
                        </div>
                    </PettIf>
                </PettTabPanel>

                <PettTabPanel header="Vendedor">
                    <div className="row g-1 mt-2 mb-1 align-items-end">
                        <PettFieldDate size="col-lg-2 col-md-3 col-6" label="DATA INICIAL" name="DATAINICIAL" value={filtros.DATAINICIAL} set={setFiltros}/>
                        <PettFieldDate size="col-lg-2 col-md-3 col-6" label="DATA FINAL" name="DATAFINAL" value={filtros.DATAFINAL} set={setFiltros}/>
                        <PettFieldLoc size="col-lg-1 col-md-2 col-4" label="VENDEDOR" name="VENDEDOR" value={filtros.VENDEDOR} set={setFiltros} keyfilter="int"
                            onClick={() => setShowLoc(true)} onBlur={(e) => localizar(VENDEDORES, e.target.value, setFiltros, mapaVendedores)} readOnly={fixo} disabled={fixo}/>
                        <PettFieldText size="col-lg-3 col-md-4 col-8" label="NOME VENDEDOR" name="VEN_NOME" value={filtros.VEN_NOME || (fixo ? '' : 'TODOS')} readOnly disabled/>
                        <div className="col-lg-4 col-12 d-flex gap-1">
                            <PettButton caption="Filtrar" icone="search" click={filtrar}/>
                            <PettButton caption="Classificação dos Clientes" icone="print" click={imprimirClassificacao}/>
                        </div>
                    </div>

                    <PettIf condicional={!!erroVendedor}>
                        <PettAlert variant="orange" className="mt-2 mb-2">{erroVendedor}</PettAlert>
                    </PettIf>

                    <PettIf condicional={!!vendedor}>
                        <div className="row g-2 mt-1">
                            <Numero rotulo="Clientes" valor={inteiro(vendedor?.CLIENTES)}/>
                            <Numero rotulo="Clientes novos no período" valor={inteiro(vendedor?.NOVOS)}/>
                            <Numero rotulo="Clientes que compraram" valor={inteiro(vendedor?.COMPRARAM)}/>
                            <Numero rotulo="Vendas no período" valor={inteiro(vendedor?.VENDAS)}/>
                            <Numero rotulo="Valor das vendas" valor={moeda(vendedor?.VALORVENDAS)}/>
                        </div>

                        <div className="row g-2 mt-1 mb-4">
                            <div className="col-lg-6">
                                <Cartao titulo="Classificação dos clientes (pela última compra)">
                                    <PettGraphic tipo="barras" titulo="Classificação dos clientes" dados={classificacao} categoria="ROTULO"
                                        series={[{ campo: 'QTDE', nome: 'Clientes' }]} formatar={inteiro} mostrarValores altura={260}/>
                                </Cartao>
                            </div>
                            <div className="col-lg-6 d-flex flex-column gap-2">
                                <Cartao titulo="Meta">
                                    <PettIf condicional={!meta}>
                                        <div className="small">{Number(vendedor?.VENDEDOR) > 0 ? 'O vendedor não tem meta ativa.' : 'Escolha um vendedor para ver a meta.'}</div>
                                    </PettIf>
                                    <PettIf condicional={!!meta}>
                                        <div className="small mb-1">De {formatarDataStr(meta?.DTINICIO)} até {formatarDataStr(meta?.DTFIM)}</div>
                                        <div className="dash-progresso" role="progressbar" aria-valuenow={percentualMeta} aria-valuemin={0} aria-valuemax={100}>
                                            <div style={{ width: Math.min(percentualMeta, 100)+'%' }}></div>
                                        </div>
                                        <div className="dash-linha"><span>Meta</span><strong>{moeda(meta?.VALOR)}</strong></div>
                                        <div className="dash-linha"><span>Vendas na meta</span><strong>{moeda(meta?.VENDAS)}</strong></div>
                                        <div className="dash-linha"><span>Meta realizada</span><strong>{percentualMeta.toLocaleString('pt-BR')}%</strong></div>
                                        <div className="dash-linha">
                                            <span>Meta diária ({inteiro(meta?.DIAS)} {Number(meta?.DIAS) === 1 ? 'dia restante' : 'dias restantes'})</span>
                                            <strong>{meta?.DIARIA === null || meta?.DIARIA === undefined ? 'N/D' : moeda(meta?.DIARIA)}</strong>
                                        </div>
                                    </PettIf>
                                </Cartao>
                                <Cartao titulo="Atendimentos por via de contato">
                                    <PettGrid listagem={vendedor?.VIAS ?? []} stripedRows emptyMessage="Nenhum atendimento baixado no período.">
                                        <PettColumn field="TEV_VIA" header="Cód."></PettColumn>
                                        <PettColumn field="VIA_DESCRICAO" header="Descrição"></PettColumn>
                                        <PettColumn field="QTDE" header="Qtde" align="right" alignHeader="right"></PettColumn>
                                    </PettGrid>
                                </Cartao>
                            </div>
                        </div>
                    </PettIf>
                </PettTabPanel>

            </PettTab>
        </ColunaCentral>
        <Rodape/>

        <VendedoresLoc showModal={showLoc} onCloseModal={(data) => { selecionar(data, setFiltros, mapaVendedores); setShowLoc(false); }}/>
    </>
}

export default Dashboard;
