////////////////////////Clock Generator

module clkgen(
input clk, input rst,
input [16:0] baudrate, 
output reg tx_clk, rx_clk
);

int tx_max =0; 
int tx_count=0;
int rx_max =0; 
int rx_count=0;

always @(posedge clk) begin

if(rst) begin
        tx_max <= 0; 
        rx_max <= 0; 
end
else begin
    case(baudrate) 

        4800: begin
            tx_max <= 14'd10416;
            rx_max <= 11'd651;
        end

        9600: begin
            tx_max <= 14'd5208;
            rx_max <= 325;
        end

        14400: begin
            tx_max <= 14'd3472;
            rx_max <= 11'd217;
        end

        19200: begin
            tx_max <= 14'd2604;
            rx_max <= 11'd163;
        end

        38400: begin
            tx_max <= 14'd1302;
            rx_max <= 11'd81;
        end

        57600: begin
            tx_max <= 14'd868;
            rx_max <= 11'd54;
        end

        default : begin
            tx_max <= 14'd5208;
            rx_max <= 11'd325;
        end
    endcase
end
end

always @(posedge clk) begin
    if(rst) begin
        tx_count <= 0;
        rx_count <= 0;
        tx_clk <= 0;
        rx_clk <= 0;

    end
    else begin
        if(tx_count < tx_max/2) 
            tx_count++;

        else begin
            tx_clk <= ~tx_clk;
            tx_count <= 0;
        end
    end
end


always @(posedge clk) begin
    if(rst) begin
        rx_count <= 0;
        rx_clk <= 0;
    end
    else begin
        if(rx_count < rx_max/2) 
            rx_count++;

        else begin
            rx_clk <= ~rx_clk;
            rx_count <= 0;
        end
    end
end
endmodule

///////////////////////UART Transmission Module

module uart_tx(
    input tx_clk, rst,
    input [7:0] tx_data,
    input [3:0] length,
    input parity_en, parity_type, 
    input tx_start,  
    output reg tx, tx_done, tx_err 
); 

bit parity_bit;
bit startbit=0;
bit stopbit =1;
int count=0;

typedef enum bit [2:0] {idle=0, start_bit=1, transmit_data=2, parity_send=3, done_transmit=4 } state_type;
state_type state = idle, next_state = idle;

always @(posedge tx_clk) begin

    if(parity_type == 1'b0) begin   /// Even Parity
            parity_bit = ^ tx_data;
        end

    else begin                     /// Odd Parity
            parity_bit = ~^(tx_data);
        end
end


always @(posedge tx_clk) begin

    if(rst)
    state <= idle;

case(state)

    idle: begin
        tx_done= 0;
        count= 0;
        tx_err=0;
        if(tx_start) begin
            state <= start_bit;
            end
        else 
            state <= idle;
        end

    start_bit: begin
        tx= startbit;
        state <= transmit_data;
    end

    transmit_data: begin

    if(count< length-1) begin
        tx= tx_data[count];
        count <= count +1;
        state <= transmit_data;
    end

    else if(parity_en) begin
    tx= tx_data[count];
        state <= parity_send;
        end
    else begin
        tx= tx_data[count];
        state <= done_transmit;
        end
    end 

    parity_send: begin
        tx= parity_bit;
        state <= done_transmit;
    end

    done_transmit: begin
        tx= stopbit;
        tx_done= 1; 
        state <= idle;
    end

    default: state <= idle;
    endcase
    end

endmodule



////////////////////// UART Receiver Module

module uart_rx(
    input rx_clk, rst,
    input [3:0] length,
    input parity_en, parity_type, 
    input rx_start, rx,
    output reg rx_done, rx_err,
    output reg [7:0] rx_data
); 

bit parity;
int count=0;
int bit_count=0;

typedef enum bit [2:0] {idle=0, start_bit=1, rec_data=2, parity_check=3, done_rec=4 } state_type;
state_type state = idle, next_state= idle;


always @(posedge rx_clk) begin
    if(rst)
    state <= idle;

case(state)

    idle: begin
            rx_done= 0;
            count= 0;
            bit_count =0;
            rx_err=0;
            state <= idle;
            rx_data = 8'd0;

        if(rx_start && !rx)        //!rx: startbit=0 received from uart_tx
            state <= start_bit;

        else begin
            state <= idle;
        end
    end

    start_bit: begin

        if (count==7 && rx)      //Check for false startbit
            state = idle; 
        else if (count== 15) 
            state <= rec_data;
        else
            state <= start_bit;
    end

    rec_data: begin

    if(count==7) begin
        rx_data[bit_count] = rx;
    end

    else if(count==15 && bit_count== (length-1)) begin
        if(parity_en) begin
            if(parity_type)
                parity = ~^(rx_data);
            else 
                parity = ^(rx_data);
            state <= parity_check;
        end
        else
            state <= done_rec;
    end
    else
            state <= rec_data;
    end

    parity_check: begin
        if (count==7) begin
            if(rx==parity)
                rx_err =1'b0;
            else
                rx_err= 1'b1;
        end

        else if(count==15) begin
            state <= done_rec;
        end
        else
            state <= parity_check;
    end

done_rec: begin
    if(count==7) begin
        if(!rx)
            rx_err= 1'b1;
        else begin
            rx_err= 1'b0;
            rx_done =1;
            end
    end
    else if(count==15) begin
        state <= idle;
    end
end
endcase
end

always @(posedge rx_clk) begin

case(state)

    idle: begin
        count<=0;
        bit_count <=0;
    end

    start_bit: begin
        if(count<15)
        count <= count+1;
        else
        count<=0;
    end

    rec_data: begin
        if(count<15)
        count <= count+1;
        else begin
        count<=0;
        bit_count <= bit_count+1;
    end 
    end

    parity_check: begin
        if(count<15)
        count <= count+1;
        else
        count<=0;
    end

    done_rec: begin
        if(count<15)
        count <= count+1;
        else
        count<=0;
        bit_count <=0;
    end

    endcase
end
endmodule

module top (
    input clk, rst,
    input [16:0] baudrate, 
    input [7:0] tx_data,
    input [3:0] length,
    input parity_en, parity_type,
    input tx_start, rx_start,
    output tx_done, tx_err, rx_done, rx_err,
    output [7:0] rx_data
    );


wire tx_clk, rx_clk;
wire tx_rx;


clkgen clk_dut (clk, rst, baudrate, tx_clk, rx_clk);
uart_tx dut_tx(tx_clk, rst, tx_data, length, parity_en, parity_type, tx_start,  
tx_rx, tx_done, tx_err);
uart_rx dut_rx(rx_clk, rst, length, parity_en, parity_type, rx_start, tx_rx,
rx_done, rx_err, rx_data);

endmodule

////////////////INTERFACE

interface uart_inf;
    logic clk, rst;
    logic [16:0] baudrate;
    logic [7:0] tx_data;
    logic [3:0] length;
    logic parity_en, parity_type;
    logic tx_start, rx_start;
    logic tx_done, tx_err, rx_done, rx_err;
    logic [7:0] rx_data;
endinterface

///////////////////VERIFICATION ENVIRONMENT

`include "uvm_macros.svh"
import uvm_pkg::*;

//////////////////TRANSACTION

class transaction extends uvm_sequence_item;
    `uvm_object_utils(transaction)

    rand bit [16:0] baudrate;
    rand bit [7:0] tx_data;
    rand bit [3:0] length;
    rand bit parity_en;
    rand bit parity_type; 
    bit rst;
    bit tx_start =1;
    bit rx_start =1;
    bit tx_done, tx_err, rx_done, rx_err;
    bit [7:0] rx_data;

    constraint baud_c {baudrate inside{4800, 9600, 14400, 19200, 38400, 57600};}
    constraint leng {length inside {5, 6, 7, 8};}
    constraint solve_order {solve length before tx_data;}
     constraint length_bound {tx_data < (1 << length);}

    function new(string name="transaction");
        super.new(name);
    endfunction

endclass


//////////////////Sequence: RANDOM BAUDRATE, FIXED LENGTH=8 & PARITY ENABLED


class sequence1 extends uvm_sequence#(transaction);
    `uvm_object_utils(sequence1)

    transaction t;

    function new(string name="sequence1");
        super.new(name);
    endfunction

    virtual task body();
        repeat(15) begin
        t= transaction::type_id::create("t");
        start_item(t);
        assert(t.randomize());
        finish_item(t);
        end
    endtask
endclass

///////////////////DRIVER

class driver extends uvm_driver #(transaction);
    `uvm_component_utils(driver)
    virtual uart_inf vif;

    transaction t;

    function new(string name="driver", uvm_component parent);
        super.new(name, parent);
    endfunction

    virtual function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        t= transaction::type_id::create("t");

        if(!uvm_config_db #(virtual uart_inf)::get(this, "", "vif", vif))
        `uvm_error("[DRV]", "Unable to access Virtual Interface");
    endfunction

    task reset_dut();
        repeat(2) begin
        vif.rst      <= 1'b1;  ///active high reset
        vif.tx_start <= 1'b0;
        vif.rx_start <= 1'b0;
        vif.tx_data  <= 8'h00;
        vif.baudrate     <= 16'h0;
        vif.length   <= 4'h0;
        vif.parity_type <= 1'b0;
        vif.parity_en   <= 1'b0;
    `uvm_info("DRV", "System Reset : Start of Simulation", UVM_MEDIUM);
        @(posedge vif.clk);
        end
  endtask

    virtual task run_phase(uvm_phase phase);
     reset_dut();
    forever begin
        seq_item_port.get_next_item(t);
        vif.rst <= t.rst;
        vif.tx_start <=t.tx_start;
        vif.rx_start <=t.rx_start;
        vif.baudrate <= t.baudrate;
        vif.tx_data <= t.tx_data;
        vif.length <= t.length;
        vif.parity_en <= t.parity_en;
        vif.parity_type <= t.parity_type;

        `uvm_info("[DRV]", $sformatf("values of Baud: %0d, length: %0d, Data_Transmitted: %d, Parity_enabled: %0d, Parity_Type: %0d", t.baudrate, t.length, t.tx_data, t.parity_en, t.parity_type), UVM_NONE)
        @(posedge vif.tx_done);
        @(posedge vif.rx_done);
        seq_item_port.item_done(t);
end
    endtask
endclass

//////////////////////////Monitor

class monitor extends uvm_monitor;
    `uvm_component_utils(monitor)

    transaction t;
    virtual uart_inf vif;
    uvm_analysis_port #(transaction) send;


    function new(string name="monitor", uvm_component parent);
        super.new(name, parent);
    endfunction

    virtual function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        t= transaction::type_id::create("t");
        send= new("send", this);

        if(!uvm_config_db #(virtual uart_inf)::get(this, "", "vif", vif))
        `uvm_error("[DRV]", "Unable to access Virtual Interface")
    endfunction

    virtual task run_phase(uvm_phase phase);

        forever begin       
            if(vif.rst) begin
                t.rst = vif.rst;
                `uvm_info("[MON]", "System reset detected", UVM_NONE)
                send.write(t);
            end
            else begin
            @(posedge vif.tx_done);
            @(posedge vif.rx_done);
            t.rst= vif.rst;
            t.tx_start = vif.tx_start;
            t.rx_start = vif.rx_start;
            t.baudrate = vif.baudrate;
            t.tx_data= vif.tx_data;
            t.length = vif.length;
            t.parity_en= vif.parity_en;
            t.parity_type = vif.parity_type;
            t.tx_done = vif.tx_done;
            t.tx_err = vif.tx_err;
            t.rx_done = vif.rx_done;
            t.rx_err = vif.rx_err;
            t.rx_data = vif.rx_data;
            `uvm_info("[MON]", $sformatf("values of Baud: %0d, length: %0d, Data_Transmitted: %d, Parity_enabled: %0d, Parity_Type: %0d, Data Received: %0d", t.baudrate, t.length, t.tx_data, t.parity_en, t.parity_type, t.rx_data), UVM_NONE)
            send.write(t);
        end
        end
        endtask
endclass

////////////////////SCOREBOARD

class scoreboard extends uvm_scoreboard;
    `uvm_component_utils(scoreboard)

    uvm_analysis_imp#(transaction, scoreboard) rec;

    function new(string name="scoreboard", uvm_component parent);
        super.new(name, parent);
    endfunction

    virtual function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        rec = new("rec", this);
    endfunction
    
    virtual function void write(transaction t);
       `uvm_info("[SCO]", $sformatf("values of Baud: %0d, length: %0d, Data_Transmitted: %d, Parity_enabled: %0d, Parity_Type: %0d, Data_Received: %0d", t.baudrate, t.length, t.tx_data, t.parity_en, t.parity_type, t.rx_data), UVM_NONE)

        if(t.tx_data == t.rx_data)
        `uvm_info("[SCO]", "TEST PASSED", UVM_NONE)
        else
        `uvm_info("[SCO]", "TEST FAILED", UVM_NONE)
 $display("-------------------------------------------");
    endfunction

endclass


////////////////////Agent
class agent extends uvm_agent;
    `uvm_component_utils(agent)

    uvm_sequencer#(transaction) seqr;
    driver drv;
    monitor mon;

    function new(string name="agent", uvm_component parent);
        super.new(name, parent);
    endfunction

    virtual function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        seqr= uvm_sequencer #(transaction)::type_id::create("seqr", this);
        drv= driver::type_id::create("drv", this);
        mon= monitor::type_id::create("mon", this);
    endfunction

    virtual function void connect_phase(uvm_phase phase);
        super.connect_phase(phase);
        drv.seq_item_port.connect(seqr.seq_item_export);
    endfunction

endclass

////////////Environment

class environment extends uvm_env;
    `uvm_component_utils(environment)

    agent agt;
    scoreboard sco;

    function new(string name="environment", uvm_component parent);
        super.new(name, parent);
    endfunction


    virtual function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        agt= agent::type_id::create("agt", this);
        sco= scoreboard::type_id::create("sco", this);
    endfunction

    virtual function void connect_phase(uvm_phase phase);
        super.connect_phase(phase);
        agt.mon.send.connect(sco.rec);
    endfunction
endclass

class test extends uvm_test;
    `uvm_component_utils(test)

    sequence1 seq1;
    environment env;

    function new(string name="test", uvm_component parent);
        super.new(name, parent);
    endfunction

    virtual function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        seq1= sequence1::type_id::create("seq1");
        env= environment::type_id::create("env", this);
    endfunction

    virtual task run_phase(uvm_phase phase);
        phase.raise_objection(this);
        seq1.start(env.agt.seqr);
        #100;
        phase.drop_objection(this);
    endtask

endclass

////////////////Test Bench

module tb;

    uart_inf inf();
    top dut (.clk(inf.clk), .rst(inf.rst), .baudrate(inf.baudrate), 
    .tx_data(inf.tx_data), .length(inf.length), 
    .parity_en(inf.parity_en), .parity_type(inf.parity_type),
    .tx_start (inf.tx_start), .rx_start(inf.rx_start),
    .tx_done(inf.tx_done), .tx_err(inf.tx_err), 
    .rx_done(inf.rx_done), .rx_err(inf.rx_err),
    .rx_data(inf.rx_data));

    initial begin
        inf.clk <=0;
    end

always #10 inf.clk<=~inf.clk;

initial begin
    uvm_config_db#(virtual uart_inf)::set(null, "*", "vif", inf);
    run_test("test");
end

initial begin
    $dumpfile("dump.vcd");
    $dumpvars;
end
endmodule