--------------------------------------------------------------------------------
-- c64u_l2: the VHDL blocks of the c64u core (T103) with flat ports, so the Verilog layer 2 files (layer2_c64u.v, and the
-- c128 and c64scpu copies) can
-- instantiate them. Gideon's records (t_io_req, t_io_resp, t_mem_req_32, ...) are built and taken apart here, as
-- cores/common/cbm_drive/cbm_drive_l2.vhd does for the drive and the GCR codec. Two entities:
--   c64u_uci_l2    the UCI (uci_unit_c64u.vhd) behind the cw window
--   c64u_c2n_l2    Gideon's tape streamer (c2n_playback_io) and recorder (c2n_record) behind the cw window
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

library work;
use work.io_bus_pkg.all;

entity c64u_uci_l2 is
port (
    io_clock    : in  std_logic;                    -- cpu_clk
    io_reset    : in  std_logic;
    io_read     : in  std_logic;
    io_write    : in  std_logic;
    io_addr     : in  std_logic_vector(12 downto 0);  -- the 8 KB range
    io_wdata    : in  std_logic_vector(7 downto 0);
    io_rdata    : out std_logic_vector(7 downto 0);
    io_ack      : out std_logic;
    io_irq      : out std_logic;                    -- io_clock

    c64_clock   : in  std_logic;                    -- the C64's ungated sys_clk
    bus_addr    : in  std_logic_vector(15 downto 0);
    ev          : in  std_logic;
    ev_addr     : in  std_logic_vector(15 downto 0);
    ev_data     : in  std_logic_vector(7 downto 0);
    ev_we       : in  std_logic;
    ev_io       : in  std_logic;
    dout        : out std_logic_vector(7 downto 0);
    oe          : out std_logic;
    c64_irq     : out std_logic;
    freeze      : out std_logic );
end entity;

architecture rtl of c64u_uci_l2 is
    signal req  : t_io_req;
    signal resp : t_io_resp;
begin
    req.read    <= io_read;
    req.write   <= io_write;
    req.address <= resize(unsigned(io_addr), 24);
    req.data    <= io_wdata;
    io_rdata    <= resp.data;
    io_ack      <= resp.ack;

    i_uci: entity work.uci_unit_c64u
    port map (
        io_clock  => io_clock,
        io_reset  => io_reset,
        io_req    => req,
        io_resp   => resp,
        io_irq    => io_irq,
        c64_clock => c64_clock,
        bus_addr  => bus_addr,
        ev        => ev,
        ev_addr   => ev_addr,
        ev_data   => ev_data,
        ev_we     => ev_we,
        ev_io     => ev_io,
        dout      => dout,
        oe        => oe,
        c64_irq   => c64_irq,
        freeze    => freeze );
end architecture;

--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

library work;
use work.io_bus_pkg.all;

entity c64u_c2n_l2 is
generic (
    g_clock_freq : natural := 100_000_000 );
port (
    clock           : in  std_logic;                -- cpu_clk
    reset           : in  std_logic;
    c64_stopped     : in  std_logic;
    phi2_tick       : in  std_logic;                -- one per C64 cycle, in clock

    -- the streamer's window (4 KB: register at 0x000, FIFO 0x800-0xFFF) and the recorder's
    pb_read         : in  std_logic;
    pb_write        : in  std_logic;
    pb_addr         : in  std_logic_vector(11 downto 0);
    pb_wdata        : in  std_logic_vector(7 downto 0);
    pb_rdata        : out std_logic_vector(7 downto 0);
    pb_ack          : out std_logic;
    rc_read         : in  std_logic;
    rc_write        : in  std_logic;
    rc_addr         : in  std_logic_vector(11 downto 0);
    rc_wdata        : in  std_logic_vector(7 downto 0);
    rc_rdata        : out std_logic_vector(7 downto 0);
    rc_ack          : out std_logic;
    rc_irq          : out std_logic;

    -- the machine's cassette port, in clock: motor on = 1; read = what the streamer puts on the line (active
    -- when read_en); sense_pressed = 1 when SENSE is low; write = the CPU port's write line
    motor_on        : in  std_logic;
    sense_pressed_i : in  std_logic;                -- the line as it is (own pulls and the pin, if used)
    sense_pull_o    : out std_logic;                -- the streamer or the recorder pull SENSE low
    read_i          : in  std_logic;                -- the read line from the pin, if used
    write_i         : in  std_logic;                -- the machine's write line
    read_o          : out std_logic;                -- the streamer's line
    read_en         : out std_logic;
    write_o         : out std_logic;                -- the streamer's write-line mode
    write_en        : out std_logic );
end entity;

architecture rtl of c64u_c2n_l2 is
    signal pb_req   : t_io_req;
    signal pb_resp  : t_io_resp;
    signal rc_req   : t_io_req;
    signal rc_resp  : t_io_resp;
    signal pb_sense : std_logic;
    signal rc_sense : std_logic;
begin
    pb_req.read    <= pb_read;
    pb_req.write   <= pb_write;
    pb_req.address <= resize(unsigned(pb_addr), 24);
    pb_req.data    <= pb_wdata;
    pb_rdata       <= pb_resp.data;
    pb_ack         <= pb_resp.ack;
    rc_req.read    <= rc_read;
    rc_req.write   <= rc_write;
    rc_req.address <= resize(unsigned(rc_addr), 24);
    rc_req.data    <= rc_wdata;
    rc_rdata       <= rc_resp.data;
    rc_ack         <= rc_resp.ack;

    i_play: entity work.c2n_playback_io
    generic map (
        g_clock_freq => g_clock_freq )
    port map (
        clock           => clock,
        reset           => reset,
        req             => pb_req,
        resp            => pb_resp,
        c64_stopped     => c64_stopped,
        generated_tick  => open,
        c2n_motor_in    => motor_on,
        c2n_motor_out   => open,
        c2n_sense_in    => sense_pressed_i,
        c2n_sense_out   => pb_sense,
        c2n_out_en_w    => write_en,
        c2n_out_en_r    => read_en,
        c2n_out_r       => read_o,
        c2n_out_w       => write_o );

    i_rec: entity work.c2n_record
    port map (
        clock           => clock,
        reset           => reset,
        req             => rc_req,
        resp            => rc_resp,
        irq             => rc_irq,
        phi2_tick       => phi2_tick,
        c64_stopped     => c64_stopped,
        pull_sense      => rc_sense,
        c2n_motor_in    => motor_on,
        c2n_motor_out   => open,
        c2n_sense       => sense_pressed_i,
        c2n_read        => read_i,
        c2n_write       => write_i );

    sense_pull_o <= pb_sense or rc_sense;
end architecture;
