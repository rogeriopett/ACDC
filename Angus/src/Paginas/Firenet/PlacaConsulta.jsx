//Atualizacoes:
//2026.12.18 - Criado a partir do EquipamentosPlaca: a placa Mercosul com o campo por cima (fonte FE-Font), os dados do veiculo,
//             o retorno do webservice e os equipamentos que ja tem a placa. Usado pelo modal EquipamentosPlaca e pela tela
//             ConsultarPlaca; o estado vem do hook useConsultaPlaca.
import { useState } from 'react';

import { PettColumn } from 'pett-componentes';
import { PettFieldText } from 'pett-componentes';
import { PettFieldTextArea } from 'pett-componentes';
import { PettGrid } from 'pett-componentes';
import { PettIf } from 'pett-componentes';
import { PettSwitch } from 'pett-componentes';

import { mascaraPlaca } from '../../Hooks/useConsultaPlaca';
import PlacaMercosul from '../../Imagens/placa_mercosul.jpg';
import './EquipamentosPlaca.css';

// props: consulta (o retorno do useConsultaPlaca) e abrir(item) opcional (clique num equipamento que ja tem a placa).
function PlacaConsulta(props) {
    const { consulta, abrir } = props;
    const { placa, setPlaca, veiculo, consultando, consultar } = consulta;
    const [ mostrarRetorno, setMostrarRetorno ] = useState(false);

    const teclaPlaca = (e) => {
        if (e.keyCode === 13) consultar();
    };

    const cadastrados = veiculo?.CADASTRADOS ?? [];

    // o JSON do data da API Brasil, indentado (CheckBox1 do Firenet).
    // Sem o RETORNO (Phill anterior a 2026.12.18), mostra o que a op devolveu, menos a lista de cadastrados.
    let retornoFormatado = '';
    if (veiculo?.RETORNO) {
        try { retornoFormatado = JSON.stringify(JSON.parse(veiculo.RETORNO), null, 2); } catch { retornoFormatado = String(veiculo.RETORNO); }
    } else if (veiculo) {
        const { CADASTRADOS: _cadastrados, ...dados } = veiculo;
        retornoFormatado = '(o Phill não devolveu o retorno completo do webservice; dados recebidos:)\n' + JSON.stringify(dados, null, 2);
    }

    return <>
        {/* placa Mercosul com o campo por cima, na fonte FE-Font (como o MaskEdit1 do FormConsultarPlaca). */}
        <div className="placa-mercosul mb-2">
            <img src={PlacaMercosul} alt="Placa Mercosul"/>
            <input name="PLACA" value={placa.PLACA} maxLength={7} placeholder="ABC1D23" autoComplete="off" spellCheck={false} autoFocus
                aria-label="Placa" disabled={consultando} onKeyDown={teclaPlaca}
                onChange={(e) => setPlaca({ PLACA: mascaraPlaca(e.target.value) })}/>
        </div>

        <PettIf condicional={!!veiculo}>
            <div className="row g-1 mb-1">
                <PettFieldText size="col-lg-4 col-md-4 col-sm-6" label="MARCA" name="MARCA" value={veiculo?.MARCA} readOnly disabled/>
                <PettFieldText size="col-lg-8 col-md-8 col-sm-6" label="MODELO" name="MODELO" value={veiculo?.MODELO} readOnly disabled/>
            </div>
            <div className="row g-1 mb-1">
                <PettFieldText size="col-lg-2 col-md-3 col-sm-6" label="ANO FAB." name="ANOFAB" value={veiculo?.ANOFAB} readOnly disabled/>
                <PettFieldText size="col-lg-2 col-md-3 col-sm-6" label="ANO MOD." name="ANOMOD" value={veiculo?.ANOMOD} readOnly disabled/>
                <PettFieldText size="col-lg-3 col-md-3 col-sm-6" label="COMBUSTÍVEL" name="COMBUSTIVEL" value={veiculo?.COMBUSTIVEL} readOnly disabled/>
                <PettFieldText size="col-lg-2 col-md-3 col-sm-6" label="COR" name="COR" value={veiculo?.COR} readOnly disabled/>
                <PettFieldText size="col-lg-3 col-md-12 col-sm-12" label="CHASSI" name="CHASSI" value={veiculo?.CHASSI} readOnly disabled/>
            </div>
            <div className="row g-1 mb-1">
                <PettFieldText size="col-lg-3 col-md-4 col-sm-12" label="RENAVAM" name="RENAVAM" value={veiculo?.RENAVAM} readOnly disabled/>
                <PettFieldText size="col-lg-9 col-md-8 col-sm-12" label="INFO" name="INFO" value={veiculo?.INFO} readOnly disabled/>
            </div>
            <div className="row g-1 mb-1 mt-3">
                <PettSwitch size="col-12" label="Mostrar retorno do webservice" checked={mostrarRetorno} onChange={(e) => setMostrarRetorno(!!e.value)}/>
                <PettIf condicional={mostrarRetorno}>
                    <PettFieldTextArea size="col-12" label="RETORNO" name="RETORNO" value={retornoFormatado} rows="10" readOnly/>
                </PettIf>
            </div>

            <h6 className="mt-3">{cadastrados.length > 0 ? `Equipamentos com a placa ${veiculo?.PLACA}` : `Nenhum outro equipamento com a placa ${veiculo?.PLACA}.`}</h6>
            <PettIf condicional={cadastrados.length > 0}>
                <PettGrid listagem={cadastrados} rowSelect={(item) => { if (abrir) abrir(item); }}>
                    <PettColumn field="EQP_CODIGO" header="Código" sortable></PettColumn>
                    <PettColumn field="EQP_DESCRICAO" header="Descrição" sortable></PettColumn>
                    <PettColumn field="EQP_SERIE" header="Placa" sortable></PettColumn>
                    <PettColumn field="EQP_CLIENTE" header="Cliente" sortable></PettColumn>
                    <PettColumn field="CLI_NOME" header="Nome" sortable></PettColumn>
                </PettGrid>
            </PettIf>
        </PettIf>
    </>
}

export default PlacaConsulta;
