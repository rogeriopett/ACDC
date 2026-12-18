//Atualizacoes:
//2026.12.18 - Criada: consulta de placa em tela propria (rota /consultarplaca), para a simples consulta, sem cadastro aberto.
//             Mesmo conteudo do modal EquipamentosPlaca (PlacaConsulta + useConsultaPlaca); o clique num equipamento que ja
//             tem a placa abre o cadastro dele.
import { useNavigate } from 'react-router-dom';

import { PettButton } from 'pett-componentes';

import { useConsultaPlaca } from '../../Hooks/useConsultaPlaca';
import BarraOpcoes from '../../Componentes/BarraOpcoes';
import BarraSuperior from '../../Componentes/BarraSuperior';
import ColunaCentral from '../../Componentes/ColunaCentral';
import Rodape from '../../Componentes/Rodape';
import PlacaConsulta from './PlacaConsulta';

function ConsultarPlaca() {
    const navigate = useNavigate();
    const consulta = useConsultaPlaca();
    const { placa, consultando, consultar, iniciar } = consulta;

    return <>
        <BarraSuperior />
        <BarraOpcoes titulo="Consultar Placa" linkBack="/">
            <PettButton caption={consultando ? 'Consultando...' : 'Consultar'} icone="search" click={consultar} disabled={consultando || !placa.PLACA}/>
            <PettButton caption="Limpar" icone="reset" click={() => iniciar('')} disabled={consultando}/>
        </BarraOpcoes>

        <ColunaCentral left="false" right="false" className="container pt-3">
            <PlacaConsulta consulta={consulta} abrir={(item) => navigate('/equipamentos/' + item.EQP_CODIGO)}/>
        </ColunaCentral>
        <Rodape />
    </>
}

export default ConsultarPlaca;
