//Atualizacoes:
//2026.11.29 - Localizadores de solicitante e medico fechavam pelo estado errado (o de medico chamava setShowVendedoresLoc, que nao existe); imports na ordem padrao.
//2026.11.29 - Geracao pelo useRelatorio (op = rel01..rel07): o botao ficava preso em "Gerando..." quando a API devolvia erro; filtros habilitados por tabela, no lugar do switch.
//2026.11.29 - off() renomeada para desabilitar() (filtros que o relatorio escolhido nao usa).
import { useState } from 'react';

import { PettButton } from 'pett-componentes';
import { PettFieldDate } from 'pett-componentes';
import { PettFieldDrop } from 'pett-componentes';
import { PettFieldLoc } from 'pett-componentes';
import { PettFieldText } from 'pett-componentes';
import { PettModal } from 'pett-componentes';

import { useLocalizar, CLIENTES, CONVENIOS, EXAMESTIPOS, VENDEDORES } from '../../Hooks/useLocalizar';
import { useRelatorio } from '../../Hooks/useRelatorio';
import ClientesLoc from '../../Componentes/Localizadores/ClientesLoc';
import ConveniosLoc from '../../Componentes/Localizadores/ConveniosLoc';
import ExamesTiposLoc from '../../Componentes/Localizadores/ExamesTiposLoc';
import VendedoresLoc from '../../Componentes/Localizadores/VendedoresLoc';
import { formatarDataFb, primeiroDiaMes, ultimoDiaMes } from '../../Funcoes';

const mapaClientes     = { COS_CLIENTE: 'CLI_CODIGO', CLI_NOME: 'CLI_NOME' };
const mapaConvenios    = { COS_CONVENIO: 'COV_CODIGO', COV_DESCRICAO: 'COV_DESCRICAO' };
const mapaExames       = { EXT_CODIGO: 'EXT_CODIGO', EXT_DESCRICAO: 'EXT_DESCRICAO' };
const mapaSolicitantes = { COS_SOLICITANTE: 'CLI_CODIGO', CLI_NOME1: 'CLI_NOME' };
const mapaMedicos      = { COS_MEDICO: 'VEN_CODIGO', VEN_NOME: 'VEN_NOME' };

// campos: filtros habilitados em cada relatorio (datas e status valem para todos).
const relatorios = [
    { value: 'rel01', label: 'Consultas por Cliente',       campos: ['cliente', 'medico', 'solicitante', 'convenio'] },
    { value: 'rel02', label: 'Consultas por Médico',        campos: ['cliente', 'medico', 'solicitante', 'convenio'] },
    { value: 'rel03', label: 'Consultas por Solicitante',   campos: ['cliente', 'medico', 'solicitante', 'convenio'] },
    { value: 'rel04', label: 'Consultas por Convênio',      campos: ['cliente', 'medico', 'solicitante', 'convenio'] },
    { value: 'rel07', label: 'Consultas por Tipo de Exame', campos: ['cliente', 'medico', 'solicitante', 'convenio', 'exame'] },
];

const selectStatus = [
    { value: 'TODAS', label: 'TODAS' },
    { value: 'ABERTAS', label: 'ABERTAS' },
    { value: 'BAIXADAS', label: 'BAIXADAS' },
    { value: 'CANCELADAS', label: 'CANCELADAS' },
];

function ConsultasRel(props) {
    const { showModal, onCloseModal } = props;
    const { localizar, selecionar } = useLocalizar();
    const { imprimir } = useRelatorio('firenet/consultas', 'ConsultasRel imprimir');
    const [ showLoc, setShowLoc ] = useState('');
    const [ relatorio, setRelatorio ] = useState({
        DATAINICIAL: formatarDataFb(primeiroDiaMes()),
        DATAFINAL: formatarDataFb(ultimoDiaMes()),
        CODIGO: 'rel01',
        COS_STATUS: 'TODAS',
        COS_CLIENTE: '',
        CLI_NOME: '',
        COS_SOLICITANTE: '',
        CLI_NOME1: '',
        COS_CONVENIO: '',
        COV_DESCRICAO: '',
        EXT_CODIGO: '',
        EXT_DESCRICAO: '',
        COS_MEDICO: '',
        VEN_NOME: '',
    });

    const campos = (relatorios.find(item => item.value === relatorio.CODIGO) || relatorios[0]).campos;
    const desabilitar = (campo) => !campos.includes(campo);

    function gerar() {
        // op = rel01..rel07 (o useRelatorio manda op=relatorio, e o campo op daqui substitui).
        imprimir({
            op: relatorio.CODIGO,
            datainicial: formatarDataFb(relatorio.DATAINICIAL),
            datafinal: formatarDataFb(relatorio.DATAFINAL),
            COS_STATUS: relatorio.COS_STATUS,
            COS_CLIENTE: desabilitar('cliente') ? '' : relatorio.COS_CLIENTE,
            CLI_NOME: desabilitar('cliente') ? '' : relatorio.CLI_NOME,
            COS_MEDICO: desabilitar('medico') ? '' : relatorio.COS_MEDICO,
            VEN_NOME: desabilitar('medico') ? '' : relatorio.VEN_NOME,
            COS_SOLICITANTE: desabilitar('solicitante') ? '' : relatorio.COS_SOLICITANTE,
            CLI_NOME1: desabilitar('solicitante') ? '' : relatorio.CLI_NOME1,
            COS_CONVENIO: desabilitar('convenio') ? '' : relatorio.COS_CONVENIO,
            COV_DESCRICAO: desabilitar('convenio') ? '' : relatorio.COV_DESCRICAO,
            EXT_CODIGO: desabilitar('exame') ? '' : relatorio.EXT_CODIGO,
            EXT_DESCRICAO: desabilitar('exame') ? '' : relatorio.EXT_DESCRICAO,
        });
    }

    function fecharLoc(data, mapa) {
        selecionar(data, setRelatorio, mapa);
        setShowLoc('');
    }

    return <>
        <PettModal show={showModal} title="Relatórios de Consultas" fechar={false} size="md">
            <div className="row g-1">
                <PettFieldDrop size="col-12" label="RELATÓRIO" name="CODIGO" value={relatorio.CODIGO} set={setRelatorio} options={relatorios}/>
                <PettFieldDate size="col-6" label="DATA INICIAL" name="DATAINICIAL" value={relatorio.DATAINICIAL} set={setRelatorio}/>
                <PettFieldDate size="col-6" label="DATA FINAL" name="DATAFINAL" value={relatorio.DATAFINAL} set={setRelatorio}/>
                <PettFieldDrop size="col-12" label="STATUS" name="COS_STATUS" value={relatorio.COS_STATUS} set={setRelatorio} options={selectStatus}/>

                <PettFieldLoc size="col-lg-3 col-md-2 col-sm-12" label="CLIENTE" name="COS_CLIENTE" value={relatorio.COS_CLIENTE} set={setRelatorio} onClick={() => setShowLoc('cliente')} onBlur={(e) => localizar(CLIENTES, e.target.value, setRelatorio, mapaClientes)} disabled={desabilitar('cliente')}/>
                <PettFieldText size="col-lg-9 col-md-10 col-sm-12" label="NOME CLIENTE" name="CLI_NOME" value={relatorio.CLI_NOME} disabled/>

                <PettFieldLoc size="col-lg-3 col-md-2 col-sm-12" label="MÉDICO" name="COS_MEDICO" value={relatorio.COS_MEDICO} set={setRelatorio} onClick={() => setShowLoc('medico')} onBlur={(e) => localizar(VENDEDORES, e.target.value, setRelatorio, mapaMedicos)} disabled={desabilitar('medico')}/>
                <PettFieldText size="col-lg-9 col-md-10 col-sm-12" label="NOME MÉDICO" name="VEN_NOME" value={relatorio.VEN_NOME} disabled/>

                <PettFieldLoc size="col-lg-3 col-md-2 col-sm-12" label="SOLICITANTE" name="COS_SOLICITANTE" value={relatorio.COS_SOLICITANTE} set={setRelatorio} onClick={() => setShowLoc('solicitante')} onBlur={(e) => localizar(CLIENTES, e.target.value, setRelatorio, mapaSolicitantes)} disabled={desabilitar('solicitante')}/>
                <PettFieldText size="col-lg-9 col-md-10 col-sm-12" label="NOME SOLICITANTE" name="CLI_NOME1" value={relatorio.CLI_NOME1} disabled/>

                <PettFieldLoc size="col-lg-3 col-md-2 col-sm-12" label="CONVÊNIO" name="COS_CONVENIO" value={relatorio.COS_CONVENIO} set={setRelatorio} onClick={() => setShowLoc('convenio')} onBlur={(e) => localizar(CONVENIOS, e.target.value, setRelatorio, mapaConvenios)} disabled={desabilitar('convenio')}/>
                <PettFieldText size="col-lg-9 col-md-10 col-sm-12" label="NOME CONVÊNIO" name="COV_DESCRICAO" value={relatorio.COV_DESCRICAO} disabled/>

                <PettFieldLoc size="col-lg-3 col-md-2 col-sm-12" label="EXAME" name="EXT_CODIGO" value={relatorio.EXT_CODIGO} set={setRelatorio} onClick={() => setShowLoc('exame')} onBlur={(e) => localizar(EXAMESTIPOS, e.target.value, setRelatorio, mapaExames)} disabled={desabilitar('exame')}/>
                <PettFieldText size="col-lg-9 col-md-10 col-sm-12" label="NOME EXAME" name="EXT_DESCRICAO" value={relatorio.EXT_DESCRICAO} disabled/>
            </div>

            <PettModal.Footer className="bg-tema2 border-0 p-0 px-1">
                <div className="w-100 d-flex justify-content-end gap-1">
                    <PettButton caption="Gerar" icone="checkmark" click={gerar}/>
                    <PettButton caption="Cancelar" icone="cancel" click={() => onCloseModal({})}/>
                </div>
            </PettModal.Footer>
        </PettModal>

        <ClientesLoc    showModal={showLoc==='cliente'}     onCloseModal={(data) => fecharLoc(data, mapaClientes)}/>
        <ClientesLoc    showModal={showLoc==='solicitante'} onCloseModal={(data) => fecharLoc(data, mapaSolicitantes)}/>
        <ConveniosLoc   showModal={showLoc==='convenio'}    onCloseModal={(data) => fecharLoc(data, mapaConvenios)}/>
        <ExamesTiposLoc showModal={showLoc==='exame'}       onCloseModal={(data) => fecharLoc(data, mapaExames)}/>
        <VendedoresLoc  showModal={showLoc==='medico'}      onCloseModal={(data) => fecharLoc(data, mapaMedicos)}/>
    </>
}

export default ConsultasRel;
